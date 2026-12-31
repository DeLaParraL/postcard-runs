import Foundation

/// How far along the runner is, in words and as a bar where a bar is honest.
public struct GoalProgress: Equatable, Sendable {
    public var line: String
    /// What comes next, such as "Next: 8 km".
    public var next: String?
    /// From 0 to 1. Nil when there is nothing fair to measure yet.
    public var fraction: Double?

    public init(_ state: RunnerState, today: Day) {
        let record = state.record
        switch state.profile.goal {
        case .firstFiveK:
            let longest = record.longestNonstop()
            if record.hasRunFiveK {
                (line, next, fraction) = ("You've run 5 km without stopping", "Pick a new goal when you're ready", 1)
            } else if record.farthestNonstop > 0 {
                let kilometers = record.farthestNonstop
                (line, next, fraction) = ("\(Self.kilometers(kilometers)) of 5 km without stopping", nil, kilometers / 5)
            } else if longest > 0 {
                // Many new runners need about 35 minutes for 5 km.
                (line, next, fraction) = ("Longest run so far: \(Wording.minutes(longest))", "Most first 5Ks take 30 to 40 minutes", min(longest / 35, 0.95))
            } else {
                (line, fraction) = ("Your first run sets the starting point", 0)
            }
        case .getFitter:
            let trend = FitnessTrend(readings: state.history.vo2Max, today: today, settings: state.engine.settings)
            line = trend == .noReadings ? "Fitness score: a few more outdoor runs needed" : "Fitness score: \(trend.headline)"
            if case .improving(_, let gain) = trend { next = "Up about \(Int(gain.rounded())) points since you started" }
        case .runFarther:
            let farthest = state.history.workouts.filter { $0.kind == .run }.compactMap(\.kilometers).max() ?? 0
            guard farthest > 0 else { (line, fraction) = ("Your first outdoor run sets the starting point", 0); return }
            line = "Longest distance: \(Self.kilometers(farthest))"
            if let target = [2.0, 3, 5, 8, 10, 15, 21.1, 30, 42.2].first(where: { $0 > farthest }) {
                (next, fraction) = ("Next: \(Self.kilometers(target))", farthest / target)
            }
        case .stayActive:
            let minutes = (0..<7).compactMap { state.history.activeMinutes[today.adding(-$0)] }.reduce(0, +)
            (line, fraction) = ("Active in the past 7 days: \(Int(minutes)) of 150 minutes", min(minutes / 150, 1))
        case nil:
            line = ""
        }
    }

    static func kilometers(_ value: Double) -> String {
        // Rounds down, so nearly 5 km never reads as 5 km.
        let tenths = (value * 10 + 0.0001).rounded(.down) / 10
        return tenths == tenths.rounded() ? "\(Int(tenths)) km" : String(format: "%.1f km", tenths)
    }
}
