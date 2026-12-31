import Foundation
import Observation

/// Looks back at one run. It points out what went well and never compares a run unfavorably with another.
@MainActor @Observable
public final class RecapViewModel {
    public struct Stat: Identifiable, Equatable, Sendable {
        public var id: String { name }
        public var name: String
        public var value: String
        public var symbol: String
    }

    public let day: Day
    private let app: AppModel
    public private(set) var detail: RunDetail?
    public private(set) var isLoading = false

    public init(day: Day, app: AppModel) {
        self.day = day
        self.app = app
    }

    private var state: RunnerState { app.state }
    /// The longest run of the day, which is the one the feedback was about.
    private var record: WorkoutRecord? { state.history.workouts(.run, from: day, through: day).max { $0.minutes < $1.minutes } }
    private var result: RunResult? { state.log.results.first { $0.day == day } }

    public func load() async {
        guard detail == nil, app.usesHealth, let record else { return }
        isLoading = true
        detail = await app.detail(of: record)
        isLoading = false
    }

    public var title: String { day == app.today ? "Today's run" : "Your run" }
    public var subtitle: String { [day.longText, result?.run.name, isIndoor ? "On a treadmill" : nil].compactMap { $0 }.joined(separator: ". ") }
    /// Without the Watch's record there is only the plan to go by, so the recap says so.
    public var note: String? {
        if record == nil { return "Your Watch's record of this run isn't here, so this shows the plan you followed." }
        return isIndoor ? "Indoors, your Watch works out the distance from how you move, so the treadmill's own screen may say something different." : nil
    }
    private var isIndoor: Bool { record?.isIndoor == true }

    public var stats: [Stat] {
        guard let record else {
            return result.map { [Stat(name: "Planned time", value: "\($0.run.totalMinutes) min", symbol: "timer")] } ?? []
        }
        var stats = [Stat(name: "Time", value: Self.clock(record.minutes), symbol: "timer")]
        if let kilometers = record.kilometers, kilometers >= 0.1 {
            stats.append(Stat(name: "Distance", value: GoalProgress.kilometers(kilometers), symbol: "point.topleft.down.to.point.bottomright.curvepath"))
            // Walks count too, so this is slower than the running parts.
            stats.append(Stat(name: "Average pace, walks included", value: "\(Self.clock(record.minutes / kilometers)) /km", symbol: "speedometer"))
        }
        if let nonstop, nonstop >= 1 { stats.append(Stat(name: "Longest without walking", value: Wording.minutes(nonstop), symbol: "figure.run")) }
        if let average = detail?.averageHeartRate { stats.append(Stat(name: "Average heart rate", value: "\(Int(average.rounded())) bpm", symbol: "heart.fill")) }
        if let highest = detail?.highestHeartRate { stats.append(Stat(name: "Highest heart rate", value: "\(Int(highest.rounded())) bpm", symbol: "arrow.up.heart.fill")) }
        return stats
    }

    private var nonstop: Double? { [record?.stretch?.minutes, result?.nonstopMinutes].compactMap { $0 }.max() }

    /// The good news, most special first.
    public var highlights: [String] {
        var lines: [String] = []
        let earlier = RunningRecord(log: state.log, history: state.history)
        let before = earlier.longestNonstop(through: day.adding(-1))
        if state.history.workouts.contains(where: { $0.kind == .run && $0.day < day }) || state.log.results.contains(where: { $0.day < day }) {
            if let nonstop, nonstop > before, before > 0 { lines.append("Your longest run without walking so far.") }
            let farthest = state.history.workouts.filter { $0.kind == .run && $0.day < day && $0.isIndoor == isIndoor }.compactMap(\.kilometers).max() ?? 0
            if let kilometers = record?.kilometers, farthest > 0, kilometers >= farthest + 0.1 { lines.append(isIndoor ? "The farthest you've gone on a treadmill." : "The farthest you've gone.") }
        } else {
            lines.append("Your very first run. That's the hardest one to start.")
        }
        if let result { lines.append(result.finishedEveryPart ? (result.run.isRealRace ? "You finished your race." : "You finished every part of the plan.") : result.run.isRealRace ? "You got to the start line, and that took weeks of training." : "You got out there. The same run will be waiting when you're ready.") }
        let days = Set(state.history.workouts(.run, from: day.adding(-6), through: day).map(\.day) + state.log.results.map(\.day).filter { $0 <= day && day - $0 < 7 })
        if days.count > 1 { lines.append("That's \(days.count) runs in 7 days.") }
        return lines
    }

    /// One gentle thought for next time.
    public var nextTime: String {
        guard let result else { return "Rest, water and a normal meal help your body adapt." }
        if result.feeling == .veryHard {
            return result.run.style == .faster ? "That was a tough one. Start the first strong part a little slower next time."
                                               : "That felt tough. Start slower next time, and walk whenever you need to."
        }
        return result.run.style.isHard ? "Tomorrow isn't a run day, so your legs can adapt." : "Easy runs like this one build your engine."
    }

    // MARK: Heart rate

    public var heartRate: [RunDetail.Beat] { detail?.heartRate ?? [] }
    public var showsChart: Bool { heartRate.count >= 3 }
    public var chartRange: ClosedRange<Double> {
        let rates = heartRate.map(\.rate)
        return ((rates.min() ?? 60) - 10)...((rates.max() ?? 160) + 10)
    }
    public var chartDescription: String {
        guard let low = heartRate.map(\.rate).min(), let high = heartRate.map(\.rate).max() else { return "" }
        return "Heart rate moved between \(Int(low.rounded())) and \(Int(high.rounded())) beats a minute"
    }
    public struct ZoneTime: Identifiable, Equatable, Sendable {
        public var id: Int { zone.number }
        public var zone: HeartZones.Zone
        public var range: String
        public var minutes: Int
        /// Compared with the fullest zone, for the length of its bar.
        public var share: Double
    }
    private var zones: HeartZones? { HeartZonesViewModel(app: app).zones }

    /// Minutes in each zone, or empty when the runner goes by feel.
    public var zoneTimes: [ZoneTime] {
        guard showsChart, let zones else { return [] }
        let counts = Dictionary(grouping: heartRate) { zones.zone(of: $0.rate) }.mapValues(\.count)
        let most = Double(counts.values.max() ?? 1)
        return HeartZones.all.map { zone in
            let minutes = counts[zone.number] ?? 0
            return ZoneTime(zone: zone, range: zones.range(zone.number...zone.number), minutes: minutes, share: Double(minutes) / most)
        }
    }

    /// Reads the zones kindly. Being above the easy range is never a failure, because the range is an estimate.
    public var zoneNote: String? {
        let times = zoneTimes
        guard !times.isEmpty, let zones else { return nil }
        if heartRate.contains(where: { $0.rate > zones.highest }) {
            return "Your heart rate went above the highest we estimated for you, so your real zones are probably a bit higher than these."
        }
        guard let result else { return "Zones are an estimate. How the run felt matters more." }
        let feel = RunFeel(result.run)
        guard let limit = feel.easyLimit else {
            return feel.zones == nil ? "Short strong parts end before your heart rate catches up, so don't worry about which zone you reached."
                                     : "Heart rate takes time to climb, so only the end of each strong part shows up in the higher zones."
        }
        let above = times.filter { $0.zone.number > limit }.reduce(0) { $0 + $1.minutes }
        // A quarter of the run is a guess at more than ordinary drift.
        return Double(above) > Double(heartRate.count) / 4
            ? "Your heart rate went above your easy range for \(Wording.minutes(Double(above))). If you could still chat, you did it right. If not, slow down or take a short walk next time."
            : "Most of this run was in your easy range, which is where your base gets built."
    }

    /// Why the chart is missing, when it is.
    public var missingChart: String? {
        guard !isLoading, !showsChart, record != nil else { return nil }
        return app.usesHealth ? "There's no heart rate for this run. It can take a while to arrive from your Watch, or it may be turned off for this app in the Health app." : nil
    }

    nonisolated static func clock(_ minutes: Double) -> String {
        let seconds = Int((minutes * 60).rounded())
        let (hours, rest) = (seconds / 3600, seconds % 3600)
        return hours > 0 ? String(format: "%d:%02d:%02d", hours, rest / 60, rest % 60) : String(format: "%d:%02d", rest / 60, rest % 60)
    }
}
