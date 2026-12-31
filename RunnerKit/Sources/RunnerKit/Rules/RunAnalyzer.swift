import Foundation

/// The longest part of a run without walking.
public struct RunStretch: Codable, Hashable, Sendable {
    public var minutes: Double
    public var kilometers: Double
    public init(minutes: Double, kilometers: Double) {
        self.minutes = minutes
        self.kilometers = kilometers
    }
}

/// Tells running from walking, minute by minute, in a run the app didn't plan.
public enum RunAnalyzer {
    /// A study of 28 adults put the switch from walking to running at 134 to 141 steps a minute.
    /// The high end is less likely to call a walk a run.
    /// https://scholarworks.umass.edu/entities/publication/f799ecd5-3db4-428a-b45b-d23ad15fa185
    static let runningSteps = 140.0
    /// For a run without step data: about 7.2 km an hour. A guess.
    static let runningMeters = 120.0

    /// `steps` and `meters` hold one value for each whole minute of the workout.
    public static func longestStretch(steps: [Double], meters: [Double]) -> RunStretch? {
        let hasSteps = steps.contains { $0 > 0 }
        guard hasSteps || meters.contains(where: { $0 > 0 }) else { return nil }
        let count = hasSteps ? steps.count : meters.count
        let isRunning = (0..<count).map { hasSteps ? steps[$0] >= runningSteps : meters[$0] >= runningMeters }

        var best = 0..<0, start = 0, pieceStart = 0, lastRunning = -10
        for minute in 0..<count where isRunning[minute] {
            let slowMinutes = minute - lastRunning - 1
            if slowMinutes > 0 {
                // One slow minute after ten of running is probably a wait at a crossing.
                // After less than that, it looks like a planned walking break.
                let isCrossing = slowMinutes == 1 && lastRunning + 1 - pieceStart >= 10
                if !isCrossing { start = minute }
                pieceStart = minute
            }
            lastRunning = minute
            if minute + 1 - start > best.count { best = start..<(minute + 1) }
        }
        let distance = best.reduce(0) { $0 + ($1 < meters.count ? meters[$1] : 0) }
        return RunStretch(minutes: Double(best.count), kilometers: distance / 1000)
    }
}

/// Looks at finished plans and at runs measured by the Watch together,
/// so a run counts whether or not the app suggested it.
public struct RunningRecord: Sendable {
    public var log: TrainingLog
    public var history: HealthHistory
    public init(log: TrainingLog, history: HealthHistory) {
        self.log = log
        self.history = history
    }

    public func longestNonstop(from first: Day = Day(number: .min), through last: Day = Day(number: .max)) -> Double {
        let planned = log.results.filter { $0.day >= first && $0.day <= last }.map(\.nonstopMinutes)
        let measured = history.workouts(.run, from: first, through: last).compactMap { $0.stretch?.minutes }
        return (planned + measured).max() ?? 0
    }

    public var farthestNonstop: Double {
        history.workouts.filter { $0.kind == .run }.compactMap { $0.stretch?.kilometers }.max() ?? 0
    }

    public var hasRunFiveK: Bool { farthestNonstop >= 5 || log.results.contains { $0.isNonstopFiveK } }

    /// The usual length of this runner's recent runs without a stop.
    func typicalMinutes(today: Day, days: Int) -> Double? {
        let first = today.adding(-days)
        let measured = history.workouts(.run, from: first, through: today.adding(-1)).compactMap { $0.stretch?.minutes }
        return Statistics.median(measured.filter { $0 >= 10 })
    }

    var firstRunDay: Day? {
        (log.results.map(\.day) + history.workouts.filter { $0.kind == .run }.map(\.day)).min()
    }
}
