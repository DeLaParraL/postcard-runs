import Foundation
import Observation

/// How a run should feel, with the runner's own heart rate zones when they are known and wanted.
@MainActor @Observable
public final class HeartZonesViewModel {
    /// Why there are or aren't numbers to show.
    public enum Status: Equatable, Sendable {
        /// Zones can mislead with some medicines and conditions, so the app asks before showing any.
        case ask
        case byFeel, needsHealth, needsBirthYear, needsReadings
        case ready(HeartZones)
    }

    public struct Row: Identifiable, Equatable, Sendable {
        public var id: Int { zone.number }
        public var zone: HeartZones.Zone
        public var range: String?
        public var isForThisRun: Bool
    }

    private let app: AppModel
    public let run: PlannedRun?
    public init(app: AppModel, run: PlannedRun? = nil) {
        self.app = app
        self.run = run
    }

    public var feel: RunFeel? { run.map(RunFeel.init) }
    public var status: Status { app.state.zoneStatus(today: app.today) }
    public var zones: HeartZones? { if case .ready(let zones) = status { zones } else { nil } }

    /// The line on Today, such as "Easy enough to talk. Zones 1 to 2, under 145 bpm."
    public var todayLine: String? {
        guard let feel else { return nil }
        guard let range else { return "\(feel.title)." }
        return "\(feel.title). \(range)."
    }

    /// The zones and beats for this run, or nil when it goes by feel.
    public var range: String? {
        guard let zones, let aim = feel?.zones else { return nil }
        let name = aim.lowerBound == aim.upperBound ? "Zone \(aim.lowerBound)" : "Zones \(aim.lowerBound) to \(aim.upperBound)"
        let when = run?.style == .faster ? ", by the last minute of a strong part" : ""
        return "\(name), \(zones.range(aim))\(when)"
    }

    public var rows: [Row] {
        HeartZones.all.map { zone in
            Row(zone: zone, range: zones.map { $0.range(zone.number...zone.number) }, isForThisRun: feel?.zones?.contains(zone.number) == true)
        }
    }

    public var explanation: String? {
        switch status {
        case .ask, .byFeel: nil
        case .needsHealth: "Your own heart rate ranges need Apple Health. You can connect it in settings. Going by feel works just as well."
        case .needsBirthYear: "Add your birth year under About you in settings to see your own heart rate ranges."
        case .needsReadings: "Your own ranges appear once your Watch has a week of resting heart rates. Until then, go by feel."
        case .ready(let zones): "Worked out from your age and your usual resting heart rate of \(Int(zones.resting.rounded())). They're yours, so don't compare them with a friend's."
        }
    }

    public static let caution = "Medicine that slows the heart, such as beta blockers. Pregnancy. A heart rhythm problem, a pacemaker or heart disease."
    public static let honesty = [
        "These ranges are an estimate, and can be off by 10 beats or more. If the number and the feeling disagree, trust the feeling.",
        "Your Watch or another app may show slightly different zones, because each one draws the lines in its own place.",
        "Heat, stress, coffee, illness and a poor night's sleep can all raise your heart rate.",
        "Never speed up just to reach a zone. If you feel chest pain, dizziness or unusual breathlessness, stop and call emergency services.",
    ]

    public static let sources = Source.zones

    public func goByFeel(_ byFeel: Bool) { app.setGoesByFeel(byFeel) }
}

extension RunnerState {
    /// The phone and the Watch both ask here, so they always agree on whether zones may be shown.
    func zoneStatus(today: Day) -> HeartZonesViewModel.Status {
        if log.goesByFeel == true { return .byFeel }
        if log.usesHealth != true { return .needsHealth }
        guard let about = log.about else { return .needsBirthYear }
        guard let resting = HeartZones.usualResting(history.restingHeartRate, today: today),
              let zones = HeartZones(age: about.age(on: today), resting: resting) else { return .needsReadings }
        return log.goesByFeel == nil ? .ask : .ready(zones)
    }
}
