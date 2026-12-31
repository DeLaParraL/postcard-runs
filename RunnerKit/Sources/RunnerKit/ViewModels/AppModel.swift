import Foundation
import Observation

/// Owns the runner's state and connects it to the outside world.
/// Screens read from their own view models, which all share this one source of truth.
@MainActor @Observable
public final class AppModel {
    public enum Sheet: Identifiable, Equatable, Sendable {
        case checkIn, runFeedback, planSent(PlannedRun), lesson(id: String), support, racePath, race, recap(Day), shoes, changeRun, getReady, stretch, strength
        public var id: String {
            switch self {
            case .checkIn: "checkIn"
            case .runFeedback: "runFeedback"
            case .planSent: "planSent"
            case .support: "support"
            case .racePath: "racePath"
            case .shoes: "shoes"
            case .race: "race"
            case .changeRun: "changeRun"
            case .getReady: "getReady"
            case .stretch: "stretch"
            case .strength: "strength"
            case .recap(let day): "recap-\(day.number)"
            case .lesson(let id): "lesson-\(id)"
            }
        }
    }

    public internal(set) var state: RunnerState
    public private(set) var guidance: Guidance?
    /// Today's weather, in memory only. Nil when it is off or couldn't be loaded.
    public private(set) var forecast: DayForecast?
    public private(set) var weatherProblem: WeatherProblem?
    /// Set on the first open, after Health has been read and before the plan begins.
    public private(set) var startingPoint: StartingPoint?
    /// Kept apart from "no runs found", so a failed read never calls an experienced runner new.
    public private(set) var couldNotReadHealth = false
    public private(set) var today: Day
    /// Rewards wait here until the runner has seen each one.
    public internal(set) var rewards: [Reward] = []
    public var sheet: Sheet?
    public var errorMessage: String?
    private var sendAfterCheckIn = false
    /// The recap opens once the stamp has had its moment.
    private var recapWaiting: Day?

    @ObservationIgnored private let health: any HealthReading
    @ObservationIgnored private let weather: (any WeatherReading)?
    @ObservationIgnored private let planSender: any PlanSending
    @ObservationIgnored private let profileStore: any ProfileStoring
    @ObservationIgnored private let logStore: any LogStoring
    @ObservationIgnored private let publisher: any SnapshotPublishing
    @ObservationIgnored private let now: () -> Date

    public init(health: any HealthReading, planSender: any PlanSending, profileStore: any ProfileStoring,
                logStore: any LogStoring, publisher: any SnapshotPublishing, weather: (any WeatherReading)? = nil, now: @escaping () -> Date = Date.init) {
        self.health = health
        self.weather = weather
        self.planSender = planSender
        self.profileStore = profileStore
        self.logStore = logStore
        self.publisher = publisher
        self.now = now
        today = Day(now())
        state = RunnerState(profile: profileStore.load(), log: logStore.load())
    }

    public enum SetupStep: Sendable { case goal, about, screening, health, start, done }

    /// The first question that still needs an answer. Health comes last, so the runner
    /// already knows what the app does when Apple's permission sheet appears.
    public var setupStep: SetupStep {
        if state.profile.goal == nil { return .goal }
        if state.log.about == nil { return .about }
        if !state.log.finishedScreening { return .screening }
        if state.log.usesHealth == nil { return .health }
        return state.needsStartingPoint ? .start : .done
    }

    // MARK: Refreshing

    /// Call when the app opens or returns to the front, and when Health has news.
    public func refresh() async {
        guard [.start, .done].contains(setupStep) else { return }
        if usesHealth {
            // Health only shows its own question when there is something new to ask.
            // If the runner declines there, the app carries on with less data.
            try? await health.requestAccess()
            do {
                state.history = try await health.history(through: now())
                couldNotReadHealth = false
            } catch {
                couldNotReadHealth = true
                if state.needsStartingPoint { return }
                // The plan and the check-in are enough to give guidance without Health.
                errorMessage = Self.healthProblem
            }
        }
        if state.needsStartingPoint {
            today = Day(now())
            startingPoint = StartingPoint(history: state.history, today: today, settings: state.engine.settings)
            return
        }
        recalculate()
        if errorMessage == Self.healthProblem, !couldNotReadHealth { errorMessage = nil }
        askAboutRun()
        await refreshWeather()
    }

    private static let healthProblem = "Apple Health couldn't be read, so today's plan uses your check-in and your last runs."

    /// The day that the feedback questions are about. It is earlier than today for a run nobody told the app about.
    public var feedbackDay: Day { state.runWaitingForFeedback(today: today)?.day ?? today }
    /// False for a run the app didn't plan, which has no parts to finish.
    public var hadPlan: Bool { state.log.entries[feedbackDay]?.run != nil || state.isRaceDay(feedbackDay) }

    private func askAboutRun() {
        if state.runWaitingForFeedback(today: today) != nil, sheet == nil, rewards.isEmpty { sheet = .runFeedback }
    }

    /// Comes last and on its own, because guidance never waits for the weather or depends on it.
    private func refreshWeather() async {
        guard state.log.usesWeather == true, let weather, [.run, .done].contains(guidance?.activity.kind) else { return }
        let time = now()
        if let forecast, Day(forecast.fetched) == Day(time), time.timeIntervalSince(forecast.fetched) < state.engine.settings.forecastMinutes * 60 { return }
        do {
            let fresh = try await weather.today(time)
            // The runner may have turned it off while it loaded.
            guard state.log.usesWeather == true else { return }
            (forecast, weatherProblem) = (fresh, nil)
        } catch {
            // Old weather is worse than none.
            (forecast, weatherProblem) = (nil, error as? WeatherProblem ?? .unavailable)
        }
    }

    public func setUsesWeather(_ uses: Bool) async {
        state.log.usesWeather = uses
        (forecast, weatherProblem) = (nil, nil)
        save()
        await refreshWeather()
    }

    /// Picks up stamps and postcards that arrived from another device.
    public func reloadProfile() {
        state.profile = profileStore.load()
        if setupStep == .done {
            startingPoint = nil
            recalculate()
        }
    }

    func recalculate() {
        today = Day(now())
        let answer = state.refresh(today: today)
        guidance = answer.guidance
        rewards += answer.rewards
        save()
    }

    func save() {
        profileStore.save(state.profile)
        logStore.save(state.log)
        if let guidance { publisher.publish(Wording.snapshot(guidance, state: state, today: today)) }
    }

    // MARK: Setting up

    public func choose(_ goal: Goal) {
        if goal != state.profile.goal { state.profile.goalSince = today }
        state.profile.goal = goal
        if setupStep == .done { recalculate() } else { save() }
    }

    /// True when the runner picked a race but a shorter plan, or base building, comes first.
    public var startsWithShorterPlan: Bool { GoalProgress(state, today: today).path != nil }

    public func tellAbout(_ about: AboutRunner) {
        state.log.about = about
        if setupStep == .done { recalculate() } else { save() }
    }

    public func setMoreRecovery(_ isOn: Bool) {
        // The two versions have different week counts, so land on the same long run instead.
        let old = RacePlan.plan(for: state.profile.racePlan, moreRecovery: state.log.moreRecovery == true)
        if let old, old.weeks.indices.contains(state.profile.raceWeek),
           let new = RacePlan.plan(for: old.goal, moreRecovery: isOn) {
            let week = old.weeks[state.profile.raceWeek]
            state.profile.raceWeek = week.kind == .race ? new.weeks.count - 1
                : new.weeks.firstIndex { $0.kind != .easier && $0.long >= week.long } ?? 0
            if week.kind == .taper { state.profile.raceWeek = new.weeks.firstIndex { $0.kind == .taper && $0.long == week.long } ?? state.profile.raceWeek }
        }
        state.log.moreRecovery = isOn
        if setupStep == .done { recalculate() } else { save() }
    }

    public func finishScreening(needsDoctor: Bool) {
        state.log.finishedScreening = true
        state.log.needsDoctor = needsDoctor
        // Those conditions can make heart rate zones misleading.
        if needsDoctor { state.log.goesByFeel = true }
        save()
    }

    public var usesHealth: Bool { state.log.usesHealth == true }

    public func setGoesByFeel(_ byFeel: Bool) {
        state.log.goesByFeel = byFeel
        save()
    }

    /// The runner's own choice, before Apple's sheet. Choosing no means Health is never opened,
    /// and it can be changed either way in settings.
    public func chooseHealth(_ uses: Bool) async {
        state.log.usesHealth = uses
        if !uses { state.history = HealthHistory() }
        save()
        await refresh()
    }

    /// For when Health can't be read at all.
    public func beginWithoutHealth() {
        begin(at: StartingPoint(history: HealthHistory(), today: today), choice: .suggested)
    }

    func begin(at start: StartingPoint, choice: StartingPoint.Choice) {
        state.begin(at: start, choice: choice, today: today)
        startingPoint = nil
        recalculate()
        // Right away, so a shorter plan never looks like a mistake.
        if startsWithShorterPlan { sheet = .racePath }
    }

    // MARK: Today

    public func answer(_ checkIn: CheckIn) async {
        let wasAskedBeforeSending = sendAfterCheckIn && sheet == .checkIn
        state.answer(checkIn, today: today)
        sheet = nil
        recalculate()
        // Closing the check-in sheet without answering calls the sending off.
        let wantsToSend = wasAskedBeforeSending
        sendAfterCheckIn = false
        if wantsToSend, case .run = guidance?.activity { await sendToWatch() }
    }

    public func answerSleptEnough(_ slept: Bool) {
        state.log.sleptEnough[today] = slept
        recalculate()
    }

    /// Asks how the runner feels first, because chest pain or illness must come before any run.
    public func sendToWatch() async {
        guard state.log.checkIns[today] != nil else {
            sendAfterCheckIn = true
            sheet = .checkIn
            return
        }
        guard case .run(let run) = guidance?.activity else { return }
        await send(run)
    }

    public func runAnyway() async {
        guard let run = state.chooseRun(today: today) else { return }
        save()
        await send(run)
    }

    private func send(_ run: PlannedRun) async {
        do {
            try await planSender.send(run, onTreadmill: state.log.onTreadmill(run))
            sheet = .planSent(run)
        } catch PlanSendingError.notAllowed {
            errorMessage = "Allow workouts for this app in Settings, then try again."
        } catch PlanSendingError.notSupported {
            errorMessage = "This iPhone can't send workouts to a Watch. Check that your Apple Watch is paired."
        } catch {
            errorMessage = "The run couldn't be sent to your Watch. Try again in a moment."
        }
    }

    public func finishRun(finishedEveryPart: Bool, feeling: RunFeeling) {
        let day = feedbackDay
        sheet = nil
        rewards += state.finishRun(finishedEveryPart: finishedEveryPart, feeling: feeling, today: day)
        recalculate()
        recapWaiting = day
        openRecapIfReady()
    }

    private func openRecapIfReady() {
        guard rewards.isEmpty, sheet == nil else { return }
        // With no recap to show, this is the moment for a question that waited behind a reward.
        guard let day = recapWaiting else { return askAboutRun() }
        recapWaiting = nil
        sheet = .recap(day)
    }

    /// Nil when Health can't be read. The recap then shows what it has.
    func detail(of run: WorkoutRecord) async -> RunDetail? { try? await health.detail(of: run) }

    public var usesTreadmill: Bool { state.log.usesTreadmill == true }
    public func setUsesTreadmill(_ uses: Bool) {
        state.log.usesTreadmill = uses
        // Landmarks and hills are outdoors, so the planned run comes back.
        if uses, case .new = state.log.changes?[today] { changeRun(nil) } else { save() }
    }

    /// Apple's question comes first, so nothing turns on when it couldn't be asked. False says it couldn't.
    @discardableResult public func setUsesRoutes(_ uses: Bool) async -> Bool {
        if uses {
            do { try await health.requestRouteAccess() } catch { return false }
        }
        state.log.usesRoutes = uses
        save()
        return true
    }
    /// Only the finished drawing leaves this function. The places themselves are dropped right away.
    func routeArt(of run: WorkoutRecord) async -> RouteArt? {
        if case .drawn(let art) = await drawRoute(of: run) { return art }
        return nil
    }

    func drawRoute(of run: WorkoutRecord) async -> RouteDrawing {
        guard usesHealth, state.log.usesRoutes == true else { return .missing }
        guard let route = try? await health.route(of: run) else { return .failed }
        guard !route.isEmpty else { return .missing }
        return RouteArt(route).map { .drawn($0) } ?? .tooShort
    }

    /// Nil goes back to the planned run.
    public func changeRun(_ change: RunChange?) {
        sheet = nil
        if state.changeRun(change, today: today) { recalculate() }
    }

    public func answerStepUp(_ accepts: Bool) {
        state.answerStepUp(accepts, today: today)
        recalculate()
    }

    public func finishStretching() {
        sheet = nil
        state.log.stretched = today
        save()
    }

    public func finishStrength() {
        sheet = nil
        rewards += state.finishStrength(today: today)
        recalculate()
    }

    /// The two routines take turns.
    public var strengthRoutine: StrengthRoutine {
        let age = state.log.about?.age(on: today) ?? 0
        return .next(done: (state.log.strengthDays ?? []).filter { $0 < today }.count, balance: age >= state.engine.settings.balanceWorkAge)
    }

    /// "I'm resting today", or "I need a rest day" when the app suggested something else.
    public func restToday() {
        sheet = nil
        rewards += state.rest(today: today)
        recalculate()
    }

    public func finishLesson(_ id: String) {
        sheet = nil
        rewards += state.finishLesson(id, today: today)
        recalculate()
    }

    /// Every change to the shoes goes through here, so it is always saved.
    func changeShoes(_ edit: (inout ShoeRack) -> Void) {
        var rack = state.log.shoes ?? ShoeRack()
        edit(&rack)
        state.log.shoes = rack
        save()
    }

    /// Opening the page or saying "not now" both keep the message away for a while.
    public func openSupport() {
        dismissSupport()
        sheet = .support
    }

    public func dismissSupport() {
        state.log.supportAnswered = today
        save()
    }

    public func startEasierWeek() {
        sheet = nil
        state.startEasierWeek(today: today)
        recalculate()
    }

    public func confirmDoctorCleared() {
        state.log.needsDoctor = false
        if state.log.checkIns[today] == .emergency { state.log.checkIns[today] = nil }
        recalculate()
    }

    public func setDetail(_ detail: RunnerProfile.Detail) {
        state.profile.detail = detail
        state.profile.hasSeenNumbersNote = true
        save()
    }

    public func dismissNumbersNote() {
        state.profile.hasSeenNumbersNote = true
        save()
    }

    public func dismissReward() {
        if !rewards.isEmpty { rewards.removeFirst() }
        openRecapIfReady()
    }

    // MARK: Lessons

    public var todaysLesson: Lesson {
        let moment: Lesson.Moment = switch guidance?.activity {
        case .rest, .getHelp, .seeDoctor: .rest
        case .strength: .strength
        case .walk: .walk
        case .run, .done, nil: guidance?.rule == .repeatRun ? .welcomeBack : .afterRun
        }
        return LessonLibrary.pick(for: moment, read: state.profile.lessonsRead)
    }
}
