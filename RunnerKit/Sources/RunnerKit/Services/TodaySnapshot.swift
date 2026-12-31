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
    /// Optional, so a snapshot saved by an earlier version still opens.
    public var art: [String]?

    public init(day: Day, title: String, detail: String, kind: Activity.Kind, run: PlannedRun? = nil, stamps: Int, isDone: Bool, art: [String]? = nil) {
        self.day = day
        self.title = title
        self.detail = detail
        self.kind = kind
        self.run = run
        self.stamps = stamps
        self.isDone = isDone
        self.art = art
    }

    /// Yesterday's advice must never be shown as today's.
    public func current(on today: Day) -> TodaySnapshot {
        guard day != today else { return self }
        return TodaySnapshot(day: today, title: "See today's plan", detail: "Open the iPhone app", kind: .rest, stamps: stamps % RunnerProfile.stampsPerPostcard, isDone: false,
                             art: stamps == RunnerProfile.stampsPerPostcard ? [] : art)
    }

    /// The stamp pictures, or plain ones for a snapshot from before they were saved.
    public var stampArt: [String] { art ?? (0..<stamps).map { "stamp-run-\($0 % Stamp.Source.run.pictures + 1)" } }

    public var stampLine: String {
        let left = RunnerProfile.stampsPerPostcard - stamps
        return left == 0 ? "Postcard complete" : "\(left) more to a postcard"
    }
}
