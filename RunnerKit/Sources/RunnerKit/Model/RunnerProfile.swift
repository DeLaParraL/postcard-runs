import Foundation

public struct Stamp: Codable, Hashable, Sendable {
    public enum Source: String, Codable, CaseIterable, Sendable {
        case run, walk, strength, lesson, rest
        public var name: String {
            switch self {
            case .run: "Run"
            case .walk: "Walk"
            case .strength: "Strength"
            case .lesson: "Lesson"
            case .rest: "Rest"
            }
        }
    }
    public var day: Day
    public var source: Source
    /// A rest day's stamp gets a gold edge when the runner also finishes a lesson.
    public var isGold: Bool
    public init(day: Day, source: Source, isGold: Bool = false) {
        self.day = day
        self.source = source
        self.isGold = isGold
    }
}

public struct EarnedPostcard: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var day: Day
    /// The race's name, on a postcard from a race.
    public var title: String?
    public init(id: String, day: Day, title: String? = nil) {
        self.id = id
        self.day = day
        self.title = title
    }
}

/// What the app creates and may sync through iCloud.
/// Heart rate, sleep, symptoms and fitness scores must never be added here:
/// App Store guideline 5.1.3 bars personal health information from iCloud.
public struct RunnerProfile: Codable, Equatable, Sendable {
    public enum Detail: String, Codable, CaseIterable, Sendable { case automatic, simple, full }

    public var goal: Goal?
    /// The day the runner chose this goal.
    public var goalSince: Day?
    public var stage: Stage = .runWalk
    /// The next session in the run and walk plan.
    public var planPosition = 0
    public var stageStarted: Day?
    /// The race plan being followed, which can be a shorter one on the way to the goal.
    public var racePlan: Goal?
    /// Weeks of that plan finished.
    public var raceWeek = 0
    public var raceWeekStarted: Day?
    /// The race on the calendar, if there is one.
    public var race: Race?
    /// Weeks finished in the VO2 max plan, and the day of the last finished hard session.
    public var fitnessWeek = 0
    public var lastHardRun: Day?
    public var detail: Detail = .automatic
    public var hasSeenNumbersNote = false
    public var stamps: [Stamp] = []
    public var postcards: [EarnedPostcard] = []
    public var lessonsRead: [String] = []

    public init(goal: Goal? = nil) { self.goal = goal }
}
