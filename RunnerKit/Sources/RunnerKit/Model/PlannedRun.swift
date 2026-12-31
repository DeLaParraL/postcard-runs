import Foundation

public struct Segment: Codable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable { case run, quick, walk }
    public var kind: Kind
    public var minutes: Double

    public init(_ kind: Kind, _ minutes: Double) {
        self.kind = kind
        self.minutes = minutes
    }

    public var label: String {
        let verb = switch kind { case .run: "Run"; case .quick: "Faster"; case .walk: "Walk" }
        return "\(verb) \(Self.time(minutes))"
    }

    static func time(_ minutes: Double) -> String {
        if minutes < 2, minutes != 1 { return "\(Int((minutes * 60).rounded())) sec" }
        let whole = minutes == minutes.rounded()
        return whole ? "\(Int(minutes)) min" : String(format: "%.1f min", minutes)
    }
}

public struct Block: Codable, Hashable, Sendable {
    public var segments: [Segment]
    public var times: Int
    public init(_ segments: [Segment], times: Int = 1) {
        self.segments = segments
        self.times = times
    }
}

/// Marks a run as part of a race plan, so finishing it can move the plan on.
public struct RaceStep: Codable, Hashable, Sendable {
    public var plan: Goal
    public var week: Int
    public var kilometers: Double
    public var isLong: Bool
    /// False when the 10 percent limit made the long run shorter than planned, so the week repeats.
    public var isFull: Bool
    public var isRace: Bool
    /// A long run that keeps the base while the runner waits for their race date.
    public var isHold: Bool?
}

/// One run the app can suggest. It knows nothing about WorkoutKit; the app translates it.
public struct PlannedRun: Codable, Hashable, Sendable {
    public enum Style: String, Codable, Sendable {
        case easy, faster, longer
        /// The day after one of these is never a run day.
        public var isHard: Bool { self != .easy }
    }

    public var name: String
    public var style: Style
    public var warmup: Double
    public var blocks: [Block]
    public var cooldown: Double
    public var race: RaceStep?
    public var fitness: FitnessStep?
    /// Set when the runner changed today's run.
    public var change: RunChange?
    /// True when the runner already stretched on the iPhone, so the Watch leaves its moves out.
    public var skipsMoves: Bool?

    /// Without a cool-down of its own, a run gets one that fits its length and effort.
    public init(name: String, style: Style = .easy, warmup: Double = 5, blocks: [Block], cooldown: Double? = nil) {
        self.name = name
        self.style = style
        self.warmup = warmup
        self.blocks = blocks
        let main = blocks.reduce(0) { $0 + Double($1.times) * $1.segments.reduce(0) { $0 + $1.minutes } }
        self.cooldown = cooldown ?? CoolDown.minutes(after: main, style: style)
    }

    /// The main part, with repeats written out.
    public var segments: [Segment] {
        blocks.flatMap { block in (0..<block.times).flatMap { _ in block.segments } }
    }

    public var totalMinutes: Int {
        Int((warmup + cooldown + segments.reduce(0) { $0 + $1.minutes }).rounded())
    }

    /// Runners are told to walk whenever they like in a real race, so finishing one doesn't prove a run without stops.
    /// The Watch's own record still can.
    public var mayIncludeWalks: Bool { isRealRace }
    /// A race on the runner's calendar. The clock starts at the line, so it has no warm-up.
    public var isRealRace: Bool { race?.isRace == true && warmup == 0 }

    public var hasWalkBreaks: Bool { segments.contains { $0.kind == .walk } }

    /// The longest stretch with no walking in it.
    public var longestNonstop: Double {
        var best = 0.0, current = 0.0
        for segment in segments {
            current = segment.kind == .walk ? 0 : current + segment.minutes
            best = max(best, current)
        }
        return best
    }

    /// A short description, such as "8 times: run 1 min, walk 90 sec".
    public var steps: [String] {
        switch change {
        case .new(.play): return ["Run \(Segment.time(mainMinutes))", "In the middle, 3 to 5 times: run faster to a landmark, then jog"]
        case .new(.hills): return ["Run 10 min to a gentle hill", "5 times: climb 30 sec, walk back down", "Run 5 min"]
        default: break
        }
        return blocks.map { block in
            let parts = block.segments.map { $0.label.lowercased() }.joined(separator: ", ")
            return block.times == 1 ? parts.prefix(1).uppercased() + parts.dropFirst() : "\(block.times) times: \(parts)"
        }
    }

    /// Every step in words, with the walks at each end. A race has none of those.
    public var stepsWithWalks: [String] {
        if isRealRace { return hasWalkBreaks ? steps : ["Start gently, settle in, and walk whenever you want"] }
        return ["Warm up with a \(Int(warmup)) minute walk"] + steps + ["Cool down with a \(Int(cooldown)) minute walk"]
    }
}
