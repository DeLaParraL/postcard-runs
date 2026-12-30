import Foundation

/// Says "improving" only when a change is bigger than the runner's normal wobble.
public enum FitnessTrend: Equatable, Sendable {
    case noReadings
    case tooEarly(latest: Double)
    case steady(latest: Double)
    case improving(latest: Double, gain: Double)

    public init(readings: [Reading], today: Day, settings: GuidanceSettings = .init()) {
        let sorted = readings.filter { $0.day <= today }.sorted { $0.day < $1.day }
        guard let first = sorted.first, let last = sorted.last else { self = .noReadings; return }
        let days = settings.trendWindowDays
        let early = sorted.filter { $0.day - first.day < days }.map(\.value)
        let recent = sorted.filter { today - $0.day < days }.map(\.value)
        // The two windows must not share readings, or a runner is compared with themselves.
        guard today - first.day >= days * 2 - 1,
              early.count >= settings.trendMinimumReadings, recent.count >= settings.trendMinimumReadings,
              let before = Statistics.median(early), let now = Statistics.median(recent) else {
            self = .tooEarly(latest: last.value)
            return
        }
        let needed = max(settings.trendMinimumGain, settings.trendVariationMultiple * Statistics.deviation(early))
        self = now - before >= needed ? .improving(latest: now, gain: now - before) : .steady(latest: now)
    }

    public var headline: String {
        switch self {
        case .noReadings: "Still learning"
        case .tooEarly(let v), .steady(let v), .improving(let v, _): String(Int(v.rounded()))
        }
    }

    public var explanation: String {
        switch self {
        case .noReadings:
            "Your Watch needs a few more outdoor walks or runs before it can estimate this. No rush."
        case .tooEarly:
            "Too early to call a change. This moves slowly and wobbles from run to run."
        case .steady:
            "Holding steady. Any difference is within your normal wobble, and people respond at very different speeds."
        case .improving(_, let gain):
            "Improving. It is up about \(Int(gain.rounded())) points since you started, which is more than your normal wobble."
        }
    }
}
