import Foundation

public enum WarningSign: String, Codable, Hashable, Sendable {
    case restingHeartRate, heartRateVariability, sleep, veryShortSleep, checkIn

    /// Under four hours of sleep counts double.
    public var weight: Int { self == .veryShortSleep ? 2 : 1 }
}

enum Statistics {
    static func median(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted(), middle = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
    }

    static func mean(_ values: [Double]) -> Double? {
        values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }

    static func deviation(_ values: [Double]) -> Double {
        guard values.count > 1, let mean = mean(values) else { return 0 }
        return (values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(values.count - 1)).squareRoot()
    }
}

/// Compares recent readings with what is usual for this runner, never with other people.
public struct RecoveryReader: Sendable {
    public var settings: GuidanceSettings
    public init(settings: GuidanceSettings = .init()) { self.settings = settings }

    /// The middle resting heart rate of the 28 days before yesterday, once there is enough data.
    public func usualRestingHeartRate(_ history: HealthHistory, today: Day) -> Double? {
        let values = window(history.restingHeartRate, endingDaysAgo: 2, days: settings.usualWindowDays, today: today)
        return values.count >= settings.minimumDaysForUsual ? Statistics.median(values) : nil
    }

    public func signs(_ history: HealthHistory, log: TrainingLog, today: Day) -> [WarningSign] {
        var signs: [WarningSign] = []

        // Apple may still revise today's value, so the rule uses yesterday's.
        if let usual = usualRestingHeartRate(history, today: today),
           let yesterday = history.restingHeartRate[today.adding(-1)],
           yesterday >= usual + settings.restingHeartRateRise {
            signs.append(.restingHeartRate)
        }

        // HRV is noisy, so it compares a week's average on a log scale, never a single day.
        let recent = window(history.heartRateVariability, endingDaysAgo: 0, days: 7, today: today).filter { $0 > 0 }.map { log2($0) }
        let earlier = window(history.heartRateVariability, endingDaysAgo: 7, days: settings.usualWindowDays, today: today).filter { $0 > 0 }.map { log2($0) }
        if recent.count >= settings.minimumRecentHRVDays, earlier.count >= settings.minimumDaysForUsual,
           let now = Statistics.mean(recent), let usual = Statistics.mean(earlier),
           now < usual - settings.hrvRangeWidth * Statistics.deviation(earlier) {
            signs.append(.heartRateVariability)
        }

        if let hours = history.night(before: today) {
            if hours < settings.veryShortSleepHours { signs.append(.veryShortSleep) }
            else if hours <= settings.shortSleepHours { signs.append(.sleep) }
        } else if log.sleptEnough[today] == false {
            signs.append(.sleep)
        }

        if log.checkIns[today] == .tiredOrSore { signs.append(.checkIn) }
        return signs
    }

    private func window(_ values: [Day: Double], endingDaysAgo: Int, days: Int, today: Day) -> [Double] {
        (endingDaysAgo..<(endingDaysAgo + days)).compactMap { values[today.adding(-$0)] }
    }
}
