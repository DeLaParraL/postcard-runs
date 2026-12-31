import Foundation

/// Made-up runners for previews and the iPhone Simulator, which has no Watch data.
/// The app only uses these in debug builds, never in one from the App Store.
public enum SampleData: String, CaseIterable, Identifiable, Sendable {
    case firstDay, casualRunner, experiencedRunner, freshMorning, tiredMorning, weekNine, toughWeek, longRunDay, collector, vo2Plan, raceWeek, raceDay, easyRuns, strengthDay

    public var id: String { rawValue }
    public var name: String {
        switch self {
        case .firstDay: "First day"
        case .casualRunner: "First day, some past runs"
        case .experiencedRunner: "First day, runs with a Watch"
        case .freshMorning: "Rested, week 3"
        case .tiredMorning: "Tired, day after a run"
        case .weekNine: "30 minutes nonstop"
        case .toughWeek: "Three hard runs in a row"
        case .longRunDay: "Half marathon long run"
        case .collector: "Lots of stamps and postcards"
        case .vo2Plan: "VO2 max plan, week 6"
        case .raceWeek: "Race in 5 days"
        case .raceDay: "Race day"
        case .easyRuns: "Three easy runs in a row"
        case .strengthDay: "Strength day"
        }
    }

    public func state(today: Day) -> RunnerState {
        var state = RunnerState()
        switch self {
        case .firstDay: return state
        case .casualRunner:
            state.history = Self.pastRuns([3, 6, 10, 15, 19, 26, 33], today: today) { index in 12 - Double(index) }
            return state
        case .experiencedRunner:
            state.history = Self.pastRuns((0..<70).map { 2 + $0 * 5 / 2 }, today: today) { index in max(4, 38 - Double(index) * 0.5) }
            return state
        default: break
        }
        state.profile.goal = .firstFiveK
        state.log.finishedScreening = true
        state.log.usesHealth = true
        state.log.about = AboutRunner(birthYear: today.year - 34)
        state.log.goesByFeel = false
        if self == .collector { state.log.usesRoutes = true }
        if self == .vo2Plan {
            state.history = Self.pastRuns([3, 5, 8, 10, 12, 15, 17, 19, 22, 24, 26, 29], today: today) { $0 % 3 == 0 ? 36 : 30 }
            state.history.vo2Max = (0..<16).map { Reading(day: today.adding(-3 - $0 * 7), value: 37.4 - Double($0) * 0.32 + ($0 % 3 == 1 ? 0.6 : -0.3)) }
            state.profile.stage = .build
            state.profile.goal = .getFitter
            (state.profile.fitnessWeek, state.profile.lastHardRun) = (5, today.adding(-8))
            return state
        }
        if self == .raceWeek || self == .raceDay {
            state.history = Self.pastRuns([2, 5, 7, 9, 12, 14, 16, 19, 21, 23, 26, 28], today: today) { $0 % 3 == 1 ? 120 : 40 }
            (state.profile.stage, state.profile.goal) = (.build, .halfMarathon)
            (state.profile.racePlan, state.profile.raceWeek, state.profile.raceWeekStarted) = (.halfMarathon, 11, today.adding(-6))
            state.profile.race = Race(name: "River City Half", distance: .halfMarathon, day: today.adding(self == .raceDay ? 0 : 5), packed: ["shoes", "clothes", "bib"])
            return state
        }
        if self == .longRunDay {
            state.history = Self.pastRuns([2, 5, 7, 9, 12, 14, 16, 19, 21, 23, 26, 28], today: today) { $0 % 3 == 1 ? 90 : 40 }
            state.profile.stage = .build
            state.profile.goal = .halfMarathon
            (state.profile.racePlan, state.profile.raceWeek, state.profile.raceWeekStarted) = (.halfMarathon, 5, today.adding(-7))
            return state
        }

        let sessions = [.weekNine, .collector, .easyRuns, .strengthDay].contains(self) ? 27 : 8
        // Runs every two or three days, ending yesterday for the tired runner and three days ago for the others.
        let lastRun = self == .tiredMorning ? 1 : self == .strengthDay ? 2 : 3
        for index in 0..<sessions {
            let fromEnd = sessions - 1 - index
            let day = today.adding(-(lastRun + (self == .strengthDay ? fromEnd * 2 : fromEnd * 7 / 3)))
            let run = RunPlanner.runWalkPlan[index]
            state.log.entries[day] = DayEntry(suggested: .run, run: run, movesPlanForward: true)
            state.history.workouts.append(WorkoutRecord(day: day, kind: .run, minutes: Double(run.totalMinutes), kilometers: Double(run.totalMinutes) / 8.5,
                                                        averageHeartRate: 142 + Double(fromEnd) * 0.6 + Double(index % 3)))
            _ = state.finishRun(finishedEveryPart: true, feeling: fromEnd < 3 && self == .toughWeek ? .veryHard : fromEnd < 3 && self == .easyRuns ? .easy : .good, today: day)
            if self == .collector { Self.fillGap(after: day, index: index, in: &state) }
        }
        if self == .weekNine {
            // One pair that is due a look, and a newer one for the last few runs.
            let old = Shoe(name: "Coral everyday pair", started: today.adding(-70), extraKilometers: 412)
            var rack = ShoeRack()
            rack.add(old, found: state.runsForShoes(), isMain: true)
            rack.add(Shoe(name: "Teal pair", started: today.adding(-2)), found: [], isMain: false)
            state.log.shoes = rack
        }
        if self != .collector { state.profile.lessonsRead = ["walk-breaks", "easy-pace"] }
        Self.addNormalDays(to: &state.history, today: today)
        if self == .weekNine { state.history.vo2Max = (1...8).map { Reading(day: today.adding(-$0 * 7), value: 32.5 - Double($0) * 0.2) } }
        if self == .tiredMorning {
            state.history.sleepHours[today] = 5.2
            state.history.restingHeartRate[today.adding(-1)] = 71
        }
        // Postcards this collection has already earned, so it doesn't open with a pile of rewards.
        if self == .collector { _ = state.refresh(today: today) }
        return state
    }

    /// Something other than a run on the next day, so a collection has every kind of stamp.
    private static func fillGap(after day: Day, index: Int, in state: inout RunnerState) {
        let next = day.adding(1), lessons = LessonLibrary.all.map(\.id)
        let kinds: [Activity.Kind] = [.rest, .walk, .rest, .strength, .walk]
        let kind = kinds[index % kinds.count]
        state.log.entries[next] = DayEntry(suggested: kind)
        if index % 6 == 5 { return }
        switch (kind, index % 4) {
        case (.rest, 0), (.walk, 1), (.strength, 3): _ = state.finishLesson(lessons[index % lessons.count], today: next)
        case (.rest, _): _ = state.rest(today: next)
        case (.walk, _): _ = state.profile.addStamp(.walk, on: next)
        default: _ = state.profile.addStamp(.strength, on: next)
        }
    }

    private static func addNormalDays(to history: inout HealthHistory, today: Day) {
        for ago in 0..<60 {
            let day = today.adding(-ago), wobble = Double((ago * 7) % 5) - 2
            history.restingHeartRate[day] = 64 + wobble / 2
            history.heartRateVariability[day] = 48 + wobble * 2
            history.sleepHours[day] = 7.4 + wobble / 6
            history.activeMinutes[day] = 18 + wobble * 3
        }
    }

    /// Runs from before the app, newest first, each with a longest stretch without walking.
    private static func pastRuns(_ daysAgo: [Int], today: Day, stretch: (Int) -> Double) -> HealthHistory {
        var history = HealthHistory()
        addNormalDays(to: &history, today: today)
        for (index, ago) in daysAgo.enumerated() {
            let minutes = stretch(index), total = max(20, minutes + 6)
            history.workouts.append(WorkoutRecord(day: today.adding(-ago), kind: .run, minutes: total, kilometers: minutes / 7 + (total - minutes) / 11,
                                                  stretch: RunStretch(minutes: minutes, kilometers: minutes / 7),
                                                  averageHeartRate: 144 + min(Double(ago) / 9, 16) + Double(index % 3)))
        }
        history.vo2Max = daysAgo.prefix(12).enumerated().map { Reading(day: today.adding(-$1), value: 34 - Double($0) * 0.2) }
        return history
    }
}

/// Stands in for Health, the Watch and saved files, all in memory.
@MainActor
public final class SampleServices: HealthReading, WeatherReading, PlanSending, ProfileStoring, LogStoring, SnapshotPublishing {
    public var profile: RunnerProfile
    public var log: TrainingLog
    public var health: HealthHistory
    public var sent: [PlannedRun] = []
    public var sentToTreadmill = false
    public var snapshot: TodaySnapshot?
    public var sendError: PlanSendingError?
    /// Set to give every minute of a run the same heart rate.
    public var heartRate: Double?

    public init(_ sample: SampleData, today: Day = Day(Date())) {
        let state = sample.state(today: today)
        (profile, log, health) = (state.profile, state.log, state.history)
    }

    /// The Fahrenheit high of a made-up day, which peaks at 3 PM.
    public var high = 72.0
    public var weatherProblem: WeatherProblem?
    public private(set) var weatherRequests = 0
    public func today(_ now: Date) async throws -> DayForecast {
        weatherRequests += 1
        if let weatherProblem { throw weatherProblem }
        let start = Calendar.current.startOfDay(for: now)
        let hours = (0..<24).map { hour in
            let fahrenheit = high - 22 * pow(sin(Double(hour - 15) / 24 * .pi), 2)
            return DayForecast.Hour(start: start.addingTimeInterval(Double(hour) * 3600), conditions: Conditions(celsius: (fahrenheit - 32) * 5 / 9, humidity: 0.5))
        }
        return DayForecast(hours: hours, fetched: now, credit: WeatherCredit(name: "Apple Weather", mark: nil, legalPage: URL(string: "https://developer.apple.com/weatherkit/data-source-attribution/")!))
    }

    /// The weather saved with every made-up run.
    public var runConditions: Conditions?
    public var accessRequests = 0
    public func requestAccess() async throws { accessRequests += 1 }
    public func history(through date: Date) async throws -> HealthHistory { health }
    /// A made-up heart rate: a warm-up, gentle waves and a cool-down.
    public func detail(of run: WorkoutRecord) async throws -> RunDetail {
        let count = max(Int(run.minutes), 1)
        let beats = (0..<count).map { minute -> RunDetail.Beat in
            let start = min(Double(minute) / 7, 1), end = min(Double(count - minute) / 5, 1)
            return RunDetail.Beat(minute: minute, rate: heartRate ?? (104 + 40 * min(start, end) + 5 * sin(Double(minute) / 2.4)).rounded())
        }
        var detail = RunDetail(heartRate: beats, averageHeartRate: beats.map(\.rate).reduce(0, +) / Double(count), highestHeartRate: beats.map(\.rate).max().map { $0 + 3 })
        detail.conditions = runConditions
        return detail
    }
    public var routeAccessError: PlanSendingError?, routeError: PlanSendingError?
    public func requestRouteAccess() async throws { if let routeAccessError { throw routeAccessError } }
    /// A made-up loop in the middle of the ocean, a little different for each day.
    public var hasRoutes = true
    public func route(of run: WorkoutRecord) async throws -> [RoutePoint] {
        if let routeError { throw routeError }
        guard hasRoutes, !run.isIndoor else { return [] }
        let kind = Double(run.day.number % 5), meters = (run.kilometers ?? 3) * 1000
        return (0...300).map { step in
            let turn = Double(step) / 300 * 2 * .pi
            let reach = meters / 7.5 * (1 + 0.28 * sin(turn * 3 + kind) + 0.14 * cos(turn * 5 - kind))
            return RoutePoint(latitude: 20 + reach * sin(turn) * (0.7 + kind * 0.06) / 111_320, longitude: -140 + reach * cos(turn) / 104_600)
        }
    }
    public func send(_ run: PlannedRun, onTreadmill: Bool) async throws {
        if let sendError { throw sendError }
        sent.append(run)
        sentToTreadmill = onTreadmill
    }
    public func load() -> RunnerProfile { profile }
    public func save(_ profile: RunnerProfile) { self.profile = profile }
    public func load() -> TrainingLog { log }
    public func save(_ log: TrainingLog) { self.log = log }
    public func publish(_ snapshot: TodaySnapshot) { self.snapshot = snapshot }

    /// Pretends the Watch recorded a run just now.
    public func recordRun(minutes: Int, day: Day = Day(Date())) {
        health.workouts.append(WorkoutRecord(day: day, kind: .run, minutes: Double(minutes), kilometers: Double(minutes) / 8.5, isIndoor: log.usesTreadmill == true))
    }

    public func makeApp() -> AppModel {
        AppModel(health: self, planSender: self, profileStore: self, logStore: self, publisher: self, weather: self)
    }
}
