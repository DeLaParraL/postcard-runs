import Foundation

/// A planned run laid out on a clock, so the Watch knows which part the runner is in.
public struct RunTimeline: Equatable, Sendable {
    public struct Step: Equatable, Sendable {
        public enum Part: Sendable { case warmup, main, cooldown }
        public var part: Part
        public var kind: Segment.Kind
        /// Seconds since the run started, without pauses.
        public var start: Double
        public var end: Double
    }

    public let steps: [Step]
    public var total: Double { steps.last?.end ?? 0 }

    public init(_ run: PlannedRun) {
        let parts = [(Step.Part.warmup, Segment(.walk, run.warmup))] + run.segments.map { (.main, $0) } + [(.cooldown, Segment(.walk, run.cooldown))]
        var steps: [Step] = [], clock = 0.0
        for (part, segment) in parts where segment.minutes > 0 {
            let end = clock + segment.minutes * 60
            steps.append(Step(part: part, kind: segment.kind, start: clock, end: end))
            clock = end
        }
        self.steps = steps
    }

    /// Nil once the plan is over.
    public func index(at elapsed: Double) -> Int? { steps.firstIndex { elapsed < $0.end } }
}

/// Decides, second by second, which zone to show and when to tap the runner's wrist.
/// It has no clock and no sensors of its own, so tests can run a whole workout in an instant.
public struct RunCoach: Equatable, Sendable {
    /// Only the first two matter while running, so a runner can tell them apart without looking.
    public enum Cue: Equatable, Sendable {
        case easeOff
        /// Time to run or walk. Nil means that the plan is over.
        case change(Segment.Kind?)
        /// The next guided move, before the running starts.
        case move
    }

    // All guesses, to be tuned on real runs.
    /// Seconds above the limit before a tap, so one odd reading or a short hill doesn't count.
    static let patience = 15.0
    /// Seconds before the same reminder can come again.
    static let quiet = 120.0
    /// Seconds after a run or walk change in which "ease off" stays silent, so the two never blur together.
    static let gapAfterChange = 8.0
    /// How far below an edge heart rate must fall before the color drops back, so it doesn't flicker.
    static let margin = 2.0
    /// Readings older than this many seconds say nothing about now.
    static let freshFor = 20.0

    public let timeline: RunTimeline
    /// The first beat of zones 2 to 5. Nil when the runner goes by feel.
    public let edges: [Int]?
    /// The highest zone that fits this run. Nil when heart rate can't guide it.
    public let limit: Int?
    private let isRace: Bool

    public private(set) var elapsed = 0.0
    /// Nil without a recent reading, or when going by feel.
    public private(set) var zone: Int?
    /// True when it's time to slow down. It turns off as soon as the zone fits again.
    public private(set) var shouldEaseOff = false
    private var stepIndex: Int?
    private var hasStarted = false
    private var aboveSince: Double?
    private var lastEaseOff: Double?
    private var lastChange: Double?

    public init(run: PlannedRun, edges: [Int]?) {
        timeline = RunTimeline(run)
        self.edges = edges?.count == 4 ? edges : nil
        limit = RunFeel(run).limit
        isRace = run.race?.isRace == true
    }

    public var step: RunTimeline.Step? { stepIndex.map { timeline.steps[$0] } }

    /// Call about once a second. Returns at most one cue, because a change of step always comes first.
    /// - Parameter age: seconds since the reading was taken.
    public mutating func update(elapsed: Double, rate: Double?, age: Double = 0) -> Cue? {
        self.elapsed = elapsed
        let index = timeline.index(at: elapsed)
        let changed = hasStarted && index != stepIndex
        let oldKind = step?.kind
        stepIndex = index
        hasStarted = true

        updateZone(rate: age <= Self.freshFor ? rate : nil)
        let wantsEaseOff = checkLimit()

        // The walk after a warmup walk isn't a change the runner has to act on.
        if changed, step == nil || step?.kind != oldKind {
            lastChange = elapsed
            return .change(step?.kind)
        }
        if wantsEaseOff, elapsed - (lastChange ?? -.infinity) >= Self.gapAfterChange, elapsed - (lastEaseOff ?? -.infinity) >= Self.quiet {
            lastEaseOff = elapsed
            return .easeOff
        }
        return nil
    }

    private mutating func updateZone(rate: Double?) {
        guard let rate, let edges else { zone = nil; return }
        let now = HeartZones.zone(of: rate, edges: edges)
        if let zone, now < zone { self.zone = min(zone, HeartZones.zone(of: rate + Self.margin, edges: edges)) } else { zone = now }
    }

    private mutating func checkLimit() -> Bool {
        // Walking is already easing off, and the end of a race is meant to be hard.
        let isRunning = step.map { $0.kind != .walk } ?? false
        guard isRunning, let zone, let limit, zone > limit, !isRace || elapsed < timeline.total / 2 else {
            aboveSince = nil
            shouldEaseOff = false
            return false
        }
        let since = aboveSince ?? elapsed
        aboveSince = since
        shouldEaseOff = elapsed - since >= Self.patience
        return shouldEaseOff
    }
}
