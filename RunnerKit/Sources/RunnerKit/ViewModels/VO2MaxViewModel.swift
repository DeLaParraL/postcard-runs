import Foundation
import Observation

/// The runner's VO2 max: the number, how it is moving and what that means.
/// It only ever compares runners with themselves.
@MainActor @Observable
public final class VO2MaxViewModel {
    public struct Point: Identifiable, Equatable, Sendable {
        public var id: Int { day.number }
        public var day: Day
        public var value: Double
    }

    private let app: AppModel
    public init(app: AppModel) { self.app = app }

    private var trend: FitnessTrend { FitnessTrend(readings: app.state.history.vo2Max, today: app.today, settings: app.state.engine.settings) }
    public var isConnected: Bool { app.usesHealth }

    public var score: String { trend.headline }
    public var hasScore: Bool { trend != .noReadings }
    public var explanation: String {
        isConnected ? trend.explanation : "Your Watch estimates this, and the app reads it from Apple Health. You can connect Health in settings."
    }

    /// A few words beside the number.
    public var status: String {
        switch trend {
        case .noReadings: "Not measured yet"
        case .tooEarly: "Early days"
        case .steady: "Holding steady"
        case .improving(_, let gain): "Up \(Int(gain.rounded())) since you started"
        }
    }
    public var isImproving: Bool { if case .improving = trend { true } else { false } }

    public var todayLine: String {
        if hasScore { return "VO2 max \(score). \(status)." }
        return isConnected ? "Your VO2 max shows up after a few outdoor runs." : "Learn what VO2 max is and how to build it."
    }

    // MARK: Building it

    public static let whyItMatters = [
        "The same pace starts to feel easier, because it uses a smaller share of your engine.",
        "You have more left over for hills, stairs and longer runs.",
        "It goes along with a healthier heart.",
    ]
    public static let whyHonesty = "The heart link comes from large studies. It can't promise a result for any one person."
    public static let howToBuild = [
        "Run easy most of the time. It does most of the work.",
        "Once you have a base, add one hard session a week.",
        "Rest after hard days, because that is when you adapt.",
        "Give it 8 to 12 weeks. Your Watch may take longer to show it.",
    ]
    public static let accuracy = "Your Watch's estimate is typically off by about 5 points either way. That's why this app only compares you with yourself."
    public static let lessonIDs = ["vo2-max", "build-vo2-max", "fitness-score", "breath-work"]

    public var lessons: [Lesson] { Self.lessonIDs.compactMap { id in LessonLibrary.all.first { $0.id == id } } }
    public var isMyGoal: Bool { app.state.profile.goal == .getFitter }

    /// What is building VO2 max for this runner right now.
    public var now: String {
        switch app.state.profile.stage {
        case .runWalk: "You're building it already. Your run and walk sessions grow your engine from the first week, so hard sessions can wait."
        case .steady: "Your easy 30-minute runs are building it now. Hard sessions open once running is a steady habit."
        case .build where isMyGoal: "You're in the 12-week plan. One hard session a week gives your engine a push, and the easy runs do the rest."
        case .build: "You have the base for the 12-week VO2 max plan. It would replace your current plan if you make it your goal."
        }
    }
    public var weeks: [PlanViewModel.WeekRow] { PlanViewModel.vo2MaxWeeks(app.state, today: app.today) }

    public var minutesThisWeek: String? {
        let minutes = app.state.history.workouts(.run, from: app.today.adding(-6), through: app.today).reduce(0) { $0 + $1.minutes }
        return minutes >= 1 ? "\(Wording.minutes(minutes)) on your runs in the past 7 days. Every one counts." : nil
    }
    public var sources: [Source] { Source.vo2Max }

    /// Each estimate from the past year.
    public var readings: [Point] {
        let recent = app.state.history.vo2Max.filter { $0.day <= app.today && app.today - $0.day <= 365 }
        // Two on one day become one point.
        return Dictionary(grouping: recent, by: \.day)
            .compactMap { day, values in Statistics.median(values.map(\.value)).map { Point(day: day, value: $0) } }
            .sorted { $0.day < $1.day }
    }

    /// The middle value of the four weeks up to each estimate, so one odd run can't bend the line.
    public var line: [Point] {
        let all = readings
        return all.map { point in
            let window = all.filter { $0.day <= point.day && point.day - $0.day < app.state.engine.settings.trendWindowDays }
            return Point(day: point.day, value: Statistics.median(window.map(\.value)) ?? point.value)
        }
    }

    public var chartRange: ClosedRange<Double> {
        let values = readings.map(\.value)
        guard let low = values.min(), let high = values.max() else { return 20...50 }
        // At least eight points tall, so a normal wobble doesn't look dramatic.
        let middle = (low + high) / 2, half = max((high - low) / 2 + 1, 4)
        return (middle - half)...(middle + half)
    }

    public var chartDescription: String {
        guard let first = line.first, let last = line.last, line.count > 1 else { return "Not enough estimates for a chart yet" }
        return "VO2 max went from about \(Int(first.value.rounded())) on \(first.day.dateText) to about \(Int(last.value.rounded())) on \(last.day.dateText)"
    }
}
