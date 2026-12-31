import Foundation

public enum HeatLevel: Int, Comparable, Sendable {
    case mild, warm, hot, tooHot
    public static func < (a: HeatLevel, b: HeatLevel) -> Bool { a.rawValue < b.rawValue }
}

public struct HeatAdvice: Equatable, Sendable {
    public var level: HeatLevel
    public var feelsLike: Double
    /// A later hour today that is no more than warm for the whole run.
    public var coolerStart: Date?
    /// When a run started later today would become hot, if it isn't yet.
    public var hotFrom: Date?
    /// The hottest it feels later today.
    public var peak: Double
}

/// Adds a note about heat to a run the plan already chose. It never picks the activity.
public struct HeatAdvisor: Sendable {
    public var settings: GuidanceSettings
    public init(settings: GuidanceSettings = .init()) { self.settings = settings }

    public func level(_ feelsLike: Double) -> HeatLevel {
        if feelsLike >= settings.tooHotFeelsLike { return .tooHot }
        if feelsLike >= settings.hotFeelsLike { return .hot }
        return feelsLike >= settings.warmFeelsLike ? .warm : .mild
    }

    /// Nil when heat isn't worth a mention, or the forecast doesn't cover the run.
    public func advice(_ forecast: DayForecast, minutes: Int, now: Date, calendar: Calendar = .current) -> HeatAdvice? {
        guard let feels = hottest(forecast, from: now, minutes: minutes) else { return nil }
        let level = level(feels)
        // Other hours a run could start at today.
        let later = forecast.hours.compactMap { hour -> (start: Date, feels: Double, isStormy: Bool)? in
            guard hour.start > now, calendar.isDate(hour.start, inSameDayAs: now),
                  settings.runHours.contains(calendar.component(.hour, from: hour.start)),
                  let feels = hottest(forecast, from: hour.start, minutes: minutes) else { return nil }
            return (hour.start, feels, covered(forecast, from: hour.start, minutes: minutes).contains(where: \.isStormy))
        }
        let hotFrom = level < .hot ? later.first { self.level($0.feels) >= .hot }?.start : nil
        guard level > .mild || hotFrom != nil else { return nil }
        let cooler = level >= .hot ? later.first { self.level($0.feels) <= .warm && !$0.isStormy }?.start : nil
        return HeatAdvice(level: level, feelsLike: feels, coolerStart: cooler, hotFrom: hotFrom, peak: max(feels, later.map(\.feels).max() ?? feels))
    }

    private func covered(_ forecast: DayForecast, from start: Date, minutes: Int) -> [DayForecast.Hour] {
        let end = start.addingTimeInterval(Double(minutes) * 60)
        return forecast.hours.filter { $0.start < end && $0.start.addingTimeInterval(3600) > start }
    }

    private func hottest(_ forecast: DayForecast, from start: Date, minutes: Int) -> Double? {
        guard forecast.hour(at: start) != nil else { return nil }
        return covered(forecast, from: start, minutes: minutes).map(\.conditions.feelsLike).max()
    }
}
