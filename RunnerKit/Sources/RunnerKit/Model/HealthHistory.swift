import Foundation

public struct WorkoutRecord: Hashable, Sendable, Identifiable {
    public enum Kind: String, Sendable { case run, walk, strength, other }
    public var id: UUID
    public var day: Day
    public var kind: Kind
    public var minutes: Double
    public var kilometers: Double?
    /// The longest stretch of running without a walk, when the Watch recorded steps or distance.
    public var stretch: RunStretch?
    public var averageHeartRate: Double?
    /// On a treadmill or another indoor run. There is no route, and the distance is an estimate.
    public var isIndoor: Bool
    /// Minutes. Anything shorter was probably started by mistake.
    static let shortestRun = 5.0

    public init(id: UUID = UUID(), day: Day, kind: Kind, minutes: Double, kilometers: Double? = nil, stretch: RunStretch? = nil,
                averageHeartRate: Double? = nil, isIndoor: Bool = false) {
        self.id = id
        self.day = day
        self.kind = kind
        self.minutes = minutes
        self.kilometers = kilometers
        self.stretch = stretch
        self.averageHeartRate = averageHeartRate
        self.isIndoor = isIndoor
    }
}

public struct Reading: Hashable, Sendable {
    public var day: Day
    public var value: Double
    public init(day: Day, value: Double) {
        self.day = day
        self.value = value
    }
}

/// What Apple Health knows, reduced to what the rules need. It is read fresh each
/// time and never saved. A missing day is simply missing, never a good or bad value.
public struct HealthHistory: Equatable, Sendable {
    public var restingHeartRate: [Day: Double]
    public var heartRateVariability: [Day: Double]
    /// Hours asleep, filed under the day the runner woke up.
    public var sleepHours: [Day: Double]
    public var activeMinutes: [Day: Double]
    public var vo2Max: [Reading]
    public var workouts: [WorkoutRecord]

    public init(restingHeartRate: [Day: Double] = [:], heartRateVariability: [Day: Double] = [:],
                sleepHours: [Day: Double] = [:], activeMinutes: [Day: Double] = [:],
                vo2Max: [Reading] = [], workouts: [WorkoutRecord] = []) {
        self.restingHeartRate = restingHeartRate
        self.heartRateVariability = heartRateVariability
        self.sleepHours = sleepHours
        self.activeMinutes = activeMinutes
        self.vo2Max = vo2Max
        self.workouts = workouts
    }

    /// Hours slept last night. Less than an hour is a nap, or a night without the Watch, so it counts as unknown.
    public func night(before day: Day) -> Double? { sleepHours[day].flatMap { $0 >= 1 ? $0 : nil } }

    public func workouts(_ kind: WorkoutRecord.Kind, from first: Day, through last: Day) -> [WorkoutRecord] {
        workouts.filter { $0.kind == kind && $0.day >= first && $0.day <= last }
    }
}
