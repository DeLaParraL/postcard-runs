import Foundation

/// The little that the widget and the Watch need. It carries no heart rate, sleep or symptoms.
public struct TodaySnapshot: Codable, Equatable, Sendable {
    public var day: Day
    public var title: String
    public var detail: String
    public var kind: Activity.Kind
    public var run: PlannedRun?
    public var stamps: Int
    public var isDone: Bool

    public init(day: Day, title: String, detail: String, kind: Activity.Kind, run: PlannedRun? = nil, stamps: Int, isDone: Bool) {
        self.day = day
        self.title = title
        self.detail = detail
        self.kind = kind
        self.run = run
        self.stamps = stamps
        self.isDone = isDone
    }

    /// Yesterday's advice must never be shown as today's.
    public func current(on today: Day) -> TodaySnapshot {
        guard day != today else { return self }
        return TodaySnapshot(day: today, title: "See today's plan", detail: "Open the iPhone app", kind: .rest, stamps: stamps % RunnerProfile.stampsPerPostcard, isDone: false)
    }

    public var stampLine: String {
        let left = RunnerProfile.stampsPerPostcard - stamps
        return left == 0 ? "Postcard complete" : "\(left) more to a postcard"
    }
}
