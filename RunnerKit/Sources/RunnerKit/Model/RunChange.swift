/// Kinds of runs that open up once a runner can run 30 minutes without stopping.
public enum RunVariety: String, Codable, CaseIterable, Sendable {
    case pickups, play, hills

    public var name: String {
        switch self {
        case .pickups: "Relaxed pickups"
        case .play: "Play run"
        case .hills: "Gentle hills"
        }
    }
    public var summary: String {
        switch self {
        case .pickups: "An easy run with four short, smooth bursts near the end. Fast but relaxed, never a sprint."
        case .play: "Pick a tree or a street light, run faster to it, then jog until you feel ready. Do that 3 to 5 times."
        case .hills: "Five short climbs on a gentle hill, walking back down each time. Running downhill is harder on your legs."
        }
    }
    public var symbol: String {
        switch self {
        case .pickups: "hare.fill"
        case .play: "signpost.right.fill"
        case .hills: "mountain.2.fill"
        }
    }
}

/// What the runner changed about today's run. The planned run is kept, so any change can be undone.
public enum RunChange: Codable, Hashable, Sendable {
    /// The whole outing in minutes, walks included.
    case shorter(Int)
    case easier, walk, split
    case new(RunVariety)

    /// True when less was done than planned, so the run says nothing about being ready for more.
    var isLighter: Bool { if case .new = self { false } else { true } }
}
