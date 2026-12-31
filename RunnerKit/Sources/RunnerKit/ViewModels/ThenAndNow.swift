import Foundation

/// Sets a runner's early runs beside their recent ones, so slow changes become visible.
/// It uses what is typical across several runs, because any two runs can differ by chance.
public struct ThenAndNow: Equatable, Sendable {
    public enum Story: Equatable, Sendable { case easierHeart, longer, steady, higherHeart }
    public struct Row: Identifiable, Equatable, Sendable {
        public var id: String { name }
        public var name: String
        public var then: String
        public var now: String
        public var symbol: String
    }

    public var story: Story
    public var title: String
    public var explanation: String
    public var thenLabel: String
    public var nowLabel: String
    public var rows: [Row]
    public var isBetter: Bool { story == .easierHeart || story == .longer }

    // All guesses, chosen so that only alike runs are compared and chance rarely counts.
    static let windowDays = 28
    static let samePace = 0.05
    static let alikeMinutes = 0.67...1.5
    static let clearBeats = 5.0
    static let clearMinutes = 5.0

    /// Nil until there are alike runs far enough apart. `usesHeartRate` is false for runners who go by feel.
    init?(history: HealthHistory, log: TrainingLog, today: Day, usesHeartRate: Bool) {
        let record = RunningRecord(log: log, history: history)
        guard let first = record.firstRunDay, today - first >= 2 * Self.windowDays else { return nil }
        let recentStart = today.adding(1 - Self.windowDays)
        let pairs = usesHeartRate ? Self.pairs(history: history, log: log, earlyEnd: first.adding(Self.windowDays), recentStart: recentStart, today: today) : []
        let drops = pairs.map(\.drop).sorted()
        let typical = drops.isEmpty ? 0 : (drops[(drops.count - 1) / 2] + drops[drops.count / 2]) / 2

        let early = record.longestNonstop(from: first, through: first.adding(13)), recent = record.longestNonstop(from: recentStart, through: today)
        let ranLonger = early > 0 && recent >= early + Self.clearMinutes

        if !pairs.isEmpty, typical >= Self.clearBeats || !ranLonger {
            // The pair shown is the most typical one, not the most flattering one.
            let pair = pairs.min { (abs($0.drop - typical), today - $0.now.day) < (abs($1.drop - typical), today - $1.now.day) }!
            (thenLabel, nowLabel) = (pair.then.day.dateText, pair.now.day.dateText)
            rows = [
                Row(name: "Average heart rate", then: "\(Int(pair.then.averageHeartRate!.rounded())) bpm", now: "\(Int(pair.now.averageHeartRate!.rounded())) bpm", symbol: "heart.fill"),
                Row(name: "Average pace", then: "\(RecapViewModel.clock(pair.then.pace!)) /km", now: "\(RecapViewModel.clock(pair.now.pace!)) /km", symbol: "speedometer"),
                Row(name: "Time", then: RecapViewModel.clock(pair.then.minutes), now: RecapViewModel.clock(pair.now.minutes), symbol: "timer"),
            ]
            if typical >= Self.clearBeats {
                story = .easierHeart
                title = "Same pace, easier on your heart"
                explanation = "Across runs like these, your heart now beats about \(Int(typical.rounded())) times a minute less at the same pace. That's a sign your engine is growing."
            } else if typical <= -Self.clearBeats {
                story = .higherHeart
                title = "Some runs ask for more"
                explanation = "Your heart rate has been a little higher at this pace lately. Heat, hills, stress, illness and poor sleep can all do that, so it doesn't mean you're losing fitness."
            } else {
                story = .steady
                title = "Holding steady"
                explanation = "Your heart works about as hard at this pace as when you started. This often takes months to change, and staying steady counts."
            }
        } else if ranLonger {
            story = .longer
            title = "Look how far you've come"
            explanation = "You can now run about \(Wording.minutes((recent - early).rounded())) longer without walking than when you started."
            (thenLabel, nowLabel) = ("Your first two weeks", "The past four weeks")
            rows = [Row(name: "Longest without walking", then: Wording.minutes(early), now: Wording.minutes(recent), symbol: "figure.run")]
            func farthest(_ from: Day, _ through: Day) -> Double? { history.workouts(.run, from: from, through: through).filter { !$0.isIndoor }.compactMap(\.kilometers).max() }
            if let before = farthest(first, first.adding(13)), let after = farthest(recentStart, today), before >= 0.1, after >= before {
                rows.append(Row(name: "Farthest run", then: GoalProgress.kilometers(before), now: GoalProgress.kilometers(after), symbol: "map"))
            }
        } else {
            return nil
        }
    }

    private struct Pair {
        var then: WorkoutRecord
        var now: WorkoutRecord
        var drop: Double { then.averageHeartRate! - now.averageHeartRate! }
    }

    /// Every early run beside every recent one at about the same pace and length. Hard sessions and races
    /// are left out, since they raise the heart rate on purpose.
    private static func pairs(history: HealthHistory, log: TrainingLog, earlyEnd: Day, recentStart: Day, today: Day) -> [Pair] {
        let hard = Set(log.results.filter { $0.run.style == .faster || $0.run.race?.isRace == true }.map(\.day))
        let runs = history.workouts.filter { run in
            guard run.kind == .run, run.day <= today, !hard.contains(run.day), (10...360).contains(run.minutes),
                  (run.kilometers ?? 0) >= 1, let rate = run.averageHeartRate, (60...220).contains(rate) else { return false }
            return true
        }
        let early = runs.filter { $0.day < earlyEnd }, recent = runs.filter { $0.day >= recentStart }
        let pairs = early.flatMap { then in
            recent.filter { now in
                // A treadmill's pace is an estimate, and there are no hills or wind, so the two don't mix.
                now.isIndoor == then.isIndoor && abs(now.pace! - then.pace!) <= then.pace! * samePace && alikeMinutes.contains(now.minutes / then.minutes)
            }.map { Pair(then: then, now: $0) }
        }
        // One hot day or one loose Watch strap shouldn't decide anything.
        guard Set(pairs.map(\.then.id)).count >= 2, Set(pairs.map(\.now.id)).count >= 2 else { return [] }
        return pairs
    }
}

extension WorkoutRecord {
    /// Minutes for each kilometer, walks included.
    var pace: Double? { kilometers.flatMap { $0 > 0 ? minutes / $0 : nil } }
}
