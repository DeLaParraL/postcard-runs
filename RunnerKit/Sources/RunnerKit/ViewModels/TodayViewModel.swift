import Foundation
import Observation

/// Turns the runner's state into exactly what the Today screen shows. It makes no health decisions.
@MainActor @Observable
public final class TodayViewModel {
    public enum MainAction: Equatable, Sendable { case sendToWatch, rest, startLesson, startStrength, confirmDoctor, none }

    public struct Number: Identifiable, Equatable, Sendable {
        public var id: String { name }
        public var name: String
        public var value: String
        public var note: String
        public var trend: [Double]
    }

    public struct Factor: Identifiable, Equatable, Sendable {
        public var id: String { name }
        public var name: String
        public var value: String
        public var explanation: String
        public var isWarning = false
    }

    private let app: AppModel
    public init(app: AppModel) { self.app = app }

    private var state: RunnerState { app.state }
    private var activity: Activity { app.guidance?.activity ?? .rest }

    public var isLoading: Bool { app.guidance == nil }
    public var isDone: Bool { state.profile.hasStamp(on: app.today) || activity == .done }
    public var kicker: String { isResting ? "Good call" : stepLabel ?? Wording.kicker(activity) }
    /// Names the shorter plan on its own run days, such as "10K plan, toward your marathon".
    private var stepLabel: String? {
        if !isDone, let change = app.guidance?.change {
            if change == .split { return state.isBetweenHalves(today: app.today) ? "Part 2 of 2" : "Part 1 of 2" }
            if case .new = change { return "Something new" }
            return "Changed to fit today"
        }
        if case .run(let run) = activity, !isDone, state.profile.goal == .getFitter {
            guard let step = run.fitness else { return "Building your VO2 max" }
            return step.week < VO2MaxPlan.weeks.count ? "VO2 max plan, week \(step.week + 1) of \(VO2MaxPlan.weeks.count)" : "Keeping your VO2 max up"
        }
        guard case .run(let run) = activity, !isDone, !run.isRealRace, let plan = run.race?.plan, let goal = state.profile.goal, plan != goal else { return nil }
        return "\(plan.shortName.prefix(1).uppercased())\(plan.shortName.dropFirst()) plan, toward your \(goal.shortName)"
    }
    public var title: String { isResting ? "Resting today" : Wording.title(activity) }
    public var reason: String { isResting ? "Your plan will be here when you're ready." : app.guidance?.reason ?? "" }

    /// What the runner on today's postcard is doing.
    public enum Scene: String, CaseIterable, Sendable { case run, walk, strength, rest }
    public var scene: Scene {
        if isPaused { return .rest }
        if let stamp = todaysStamp {
            return switch stamp.source { case .run: .run; case .walk: .walk; case .strength: .strength; case .rest, .lesson: .rest }
        }
        return switch activity { case .run: .run; case .walk: .walk; case .strength: .strength; default: .rest }
    }
    /// The picture's name in the app's asset catalog.
    public func picture(_ time: TimeOfDay) -> String { "today-\(time.rawValue)-\(scene.rawValue)" }
    public var today: Day { app.today }
    public var todaysStamp: Stamp? { state.profile.stamp(on: app.today) }

    /// Everything else a runner can do with today's plan, behind one button.
    public enum Choice: String, Identifiable, Sendable {
        case changeRun, rest, finishedRun, finishedForToday, runAnyway, lesson
        public var id: String { rawValue }
        public var name: String {
            switch self {
            case .changeRun: "Change today's run"
            case .rest: "I need a rest day"
            case .finishedRun: "I finished a run"
            case .finishedForToday: "That's enough for today"
            case .runAnyway: "Run anyway"
            case .lesson: "Do a lesson instead"
            }
        }
    }
    public var choices: [Choice] {
        var result: [Choice] = []
        if changeRow != nil { result.append(.changeRun) }
        if mainAction == .startStrength { result.append(.lesson) }
        if canAskForRest { result.append(.rest) }
        if canReportRun { result.append(isBetweenHalves ? .finishedForToday : .finishedRun) }
        if canRunAnyway { result.append(.runAnyway) }
        return result
    }

    /// No cheerful greeting above a health warning.
    public func greeting(_ time: TimeOfDay) -> String? { isPaused || isLoading ? nil : time.greeting }

    public var plan: [Segment] {
        guard case .run(let run) = activity, !isDone else { return [] }
        return run.segments
    }
    public var planSteps: [String] {
        guard case .run(let run) = activity, !isDone else { return [] }
        return run.stepsWithWalks
    }

    public var mainAction: MainAction {
        switch activity {
        case .seeDoctor: return .confirmDoctor
        case .getHelp, .done: return .none
        case .run: return isDone ? .none : .sendToWatch
        case .rest: return isDone ? .none : .rest
        case .walk: return isDone ? .none : .startLesson
        case .strength: return isDone ? .none : .startStrength
        }
    }

    /// On any other day the runner can still ask for rest, without giving a reason.
    public var canAskForRest: Bool { !isPaused && mainAction != .rest && state.canRest(today: app.today) }
    /// A rest day's lesson is an extra: it adds the gold edge.
    public var offersGoldLesson: Bool { !isPaused && (mainAction == .rest || state.lessonPrize(today: app.today) == .goldEdge) }
    /// A health concern reported after resting must still be what the runner sees.
    public var isResting: Bool { !isPaused && state.profile.stamp(on: app.today)?.source == .rest }
    private var isPaused: Bool { [.getHelp, .seeDoctor].contains(activity.kind) }
    /// One gentle question at a time.
    public var supportMessage: String? {
        guard !isPaused, !asksAboutRest, let reason = state.supportReason(today: app.today) else { return nil }
        return SupportViewModel(app: app).message(for: reason)
    }

    /// Today's run, while it is still to come.
    public var run: PlannedRun? {
        guard case .run(let run) = activity, !isDone else { return nil }
        return run
    }

    /// The row that opens the page for changing today's run.
    public var changeRow: (text: String, link: String)? {
        guard !isDone, !isPaused, state.changeableRun(today: app.today) != nil else { return nil }
        if app.guidance?.change != nil { return ("You changed today's run", "Change it again or go back") }
        return state.varieties(today: app.today).isEmpty ? ("Short on time, or heavy legs?", "Change today's run")
                                                        : ("Want something different today?", "Make it shorter, easier or new")
    }

    public var stepUp: StepUp? { isDone || isPaused ? nil : state.stepUpOffer(today: app.today) }
    public var isBetweenHalves: Bool { !isDone && state.isBetweenHalves(today: app.today) }
    public var hasStretched: Bool { state.log.stretched == app.today }

    /// Before and during advice, only while a run is still to come.
    public var fuel: FuelGuide? {
        guard case .run(let run) = activity, !isDone else { return nil }
        return FuelGuide(minutes: Double(run.totalMinutes), isRace: run.race?.isRace == true)
    }

    /// Eating well the day before helps a long run, so say it while there is still time.
    public var longRunNote: String? {
        guard fuel == nil, !isPaused, let rule = app.guidance?.rule, ![.unwell, .afterMarathon].contains(rule),
              let minutes = state.longRunAhead(today: app.today) else { return nil }
        return "Your next run is planned for about \(minutes) minutes. Eat well today, with plenty of carbs, and get a drink and a snack ready to bring."
    }

    /// Stays on the screen for the rest of the day, because people often eat later.
    public var refuelTip: RefuelTip? { isPaused ? nil : state.refuelTip(today: app.today) }
    public var showsDone: Bool { isDone && !isPaused }
    /// Several rest days in a row can mean illness, pain or low spirits, so the app asks. It takes nothing away.
    public var asksAboutRest: Bool { isResting && state.restDaysInARow(today: app.today) >= 3 }

    /// Without Apple Health the app can't see that a run happened, so the runner can say so.
    public var canReportRun: Bool {
        guard !isDone, state.log.entries[app.today]?.run != nil else { return false }
        return !state.log.results.contains { $0.day == app.today }
    }

    /// Today's run can be looked at again for the rest of the day.
    public var hasRecap: Bool { !isPaused && state.log.results.contains { $0.day == app.today } }

    public var canRunAnyway: Bool { !isDone && app.guidance?.canChooseRun == true }
    public var asksHowYouFeel: Bool { !isDone && state.log.checkIns[app.today] == nil }
    public var asksAboutSleep: Bool {
        !isDone && state.history.night(before: app.today) == nil && state.log.sleptEnough[app.today] == nil
    }

    /// How to earn today's stamp, for the days with more than one way.
    public var stampHint: String? {
        guard !isDone else { return nil }
        return switch activity {
        case .strength: "Do the routine, record strength on your Watch or finish a short lesson. Any of them earns today's stamp."
        case .walk: "Do it with your Watch or finish a short lesson. Either one earns today's stamp."
        default: nil
        }
    }

    public var doctorNote: String? {
        app.guidance?.suggestsDoctor == true
            ? "Your numbers have been off for five days. If you feel unwell, it's worth talking to a doctor." : nil
    }

    public var doneText: String {
        switch state.profile.stamps.last?.source {
        case .rest where isResting: "Thank you for listening to your body. See you tomorrow!"
        case .run where state.profile.hasStamp(on: app.today): "Your run earned a stamp. Recovery is when your body adapts."
        case .lesson where state.profile.hasStamp(on: app.today): "Your lesson earned a stamp. Rest well."
        case .walk where state.profile.hasStamp(on: app.today): "Your walk earned a stamp. Easy days count."
        case .strength where state.profile.hasStamp(on: app.today): "Your strength work earned a stamp."
        default: "Recovery is when your body adapts."
        }
    }

    // MARK: Stamps and goal

    public var stampsFilled: Int {
        let onCard = state.profile.stampsOnCard
        return onCard == 0 && state.profile.hasStamp(on: app.today) ? RunnerProfile.stampsPerPostcard : onCard
    }
    public var stamps: [Stamp] { state.profile.newestStamps(stampsFilled) }
    public var stampLabel: String { "\(stampsFilled) of \(RunnerProfile.stampsPerPostcard) stamps" }
    public var postcardName: String {
        stampsFilled == RunnerProfile.stampsPerPostcard
            ? PostcardCatalog.stampCard(set: state.profile.stamps.count / RunnerProfile.stampsPerPostcard - 1).name
            : state.profile.cardInProgress.name
    }
    public var goalName: String { state.profile.goal?.name ?? "" }
    public var goal: GoalProgress { GoalProgress(state, today: app.today) }

    // MARK: Numbers that appear as the runner grows

    public var showsNumbers: Bool { state.showsNumbers }
    public var showsNumbersNote: Bool { showsNumbers && !state.profile.hasSeenNumbersNote }

    public var numbers: [Number] {
        let week = (0..<7).reversed().map { app.today.adding(-$0) }
        var result: [Number] = []
        if let hours = state.history.night(before: app.today) {
            result.append(Number(name: "Sleep", value: Wording.hours(hours), note: hours > state.engine.settings.shortSleepHours ? "Enough" : "Short",
                                 trend: week.compactMap { state.history.sleepHours[$0] }))
        }
        if let rate = state.history.restingHeartRate[app.today.adding(-1)] {
            let usual = state.engine.recovery.usualRestingHeartRate(state.history, today: app.today)
            result.append(Number(name: "Resting heart", value: "\(Int(rate.rounded()))", note: usual.map { "Usual is \(Int($0.rounded()))" } ?? "Learning your usual",
                                 trend: week.compactMap { state.history.restingHeartRate[$0] }))
        }
        let longest = state.record.longestNonstop()
        if longest > 0 {
            let days = DayContext(today: app.today, profile: state.profile, log: state.log, history: state.history).runDays.sorted().suffix(7)
            result.append(Number(name: "Longest run", value: "\(Int(longest)) min", note: "Without stopping",
                                 trend: days.map { state.record.longestNonstop(from: $0, through: $0) }))
        }
        return result
    }

    // MARK: See why

    public var whyTitle: String {
        switch activity {
        case .run: "Why this run"
        case .rest: "Why you should rest"
        case .walk: "Why a walk"
        case .strength: "Why strength"
        case .done: "Why you're done"
        case .getHelp, .seeDoctor: "Why your plan is on hold"
        }
    }

    public var factors: [Factor] {
        let signs = app.guidance?.signs ?? [], history = state.history, today = app.today
        var list: [Factor] = []
        if let checkIn = state.log.checkIns[today] {
            list.append(Factor(name: "How you feel", value: CheckIn.everyday.contains(checkIn) ? checkIn.name : "Not well",
                               explanation: "Only you can tell the app about soreness, pain or illness.",
                               isWarning: ![.great, .okay].contains(checkIn)))
        }
        if let hours = history.night(before: today) {
            let short = signs.contains(.sleep) || signs.contains(.veryShortSleep)
            list.append(Factor(name: "Sleep", value: Wording.hours(hours),
                               explanation: short ? "Six hours or less makes a run feel harder." : "More than six hours, so sleep isn't holding you back.", isWarning: short))
        } else {
            list.append(Factor(name: "Sleep", value: signs.contains(.sleep) ? "Short" : "No data",
                               explanation: app.usesHealth ? "No sleep data was found. Wear your Watch to bed, or check that this app can read Sleep in the Health app." : "Apple Health isn't connected, so the app goes by what you tell it.", isWarning: signs.contains(.sleep)))
        }
        if let rate = history.restingHeartRate[today.adding(-1)] {
            if let usual = state.engine.recovery.usualRestingHeartRate(history, today: today) {
                let high = signs.contains(.restingHeartRate)
                list.append(Factor(name: "Resting heart rate", value: "\(Int(rate.rounded()))",
                                   explanation: "Your usual is \(Int(usual.rounded())). " + (high ? "A higher number can mean your body is still working to recover." : "Yesterday was close to it."), isWarning: high))
            } else {
                list.append(Factor(name: "Resting heart rate", value: "Learning", explanation: "Still learning your usual. It takes about two weeks of wearing your Watch."))
            }
        }
        if signs.contains(.heartRateVariability) {
            list.append(Factor(name: "Heart rate variability", value: "Low", explanation: "This week's average is below your usual range. It is a noisy number, so it never decides alone.", isWarning: true))
        }
        let context = DayContext(today: today, profile: state.profile, log: state.log, history: history)
        if let since = context.daysSinceRun {
            list.append(Factor(name: "Last run", value: since == 1 ? "Yesterday" : "\(since) days ago",
                               explanation: state.profile.stage < .build ? "New runners do better with a day between runs." : "A day off follows every faster or longer run."))
        }
        list.append(Factor(name: "Fitness level", value: state.profile.stage.name, explanation: state.profile.stage.summary))
        if let goal = state.profile.goal {
            let explanation = switch activity {
            case .run(let run) where run.style.isHard: "This week's harder run is chosen for this goal."
            case .run: "Easy runs are the base for this goal."
            default: "A day without running doesn't set you back."
            }
            list.append(Factor(name: "Goal", value: goal.name, explanation: explanation))
        }
        return list
    }
}
