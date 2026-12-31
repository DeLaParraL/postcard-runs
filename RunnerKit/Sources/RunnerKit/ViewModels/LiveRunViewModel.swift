import Foundation
import Observation

/// The words on the Watch during a run. They are few and big, because a runner gives them half a second.
@MainActor @Observable
public final class LiveRunViewModel {
    public private(set) var coach: RunCoach
    public private(set) var heartRate: Int?
    /// The guided move right now, near the end of the warm-up walk.
    public private(set) var move: GuidedMove?
    private var moveLeft = 0.0
    private let feel: RunFeel
    private let skipsMoves: Bool

    public init(run: PlannedRun, edges: [Int]?) {
        coach = RunCoach(run: run, edges: edges)
        feel = RunFeel(run)
        skipsMoves = run.skipsMoves == true
    }

    public func update(elapsed: Double, rate: Double?, age: Double = 0) -> RunCoach.Cue? {
        let cue = coach.update(elapsed: elapsed, rate: rate, age: age)
        heartRate = coach.zone == nil ? nil : rate.map { Int($0.rounded()) }
        let next = guidedMove
        let isNew = next != nil && next?.move != move
        (move, moveLeft) = (next?.move, next?.left ?? 0)
        return cue ?? (isNew ? .move : nil)
    }

    /// The moves take the last part of the walk, so the run isn't longer than planned and muscles are warm first.
    private var guidedMove: (move: GuidedMove, left: Double)? {
        let needed = Double(GuidedMove.warmUp.count) * GuidedMove.seconds
        guard !skipsMoves, let step = coach.step, step.part == .warmup, step.end - step.start >= needed * 2 else { return nil }
        return GuidedMove.at(coach.elapsed - (step.end - needed), in: GuidedMove.warmUp)
    }

    /// The color to fill the screen with, or nil for none.
    public var zone: Int? { coach.zone }
    public var shouldEaseOff: Bool { coach.shouldEaseOff }

    /// "Run", "Walk" and so on.
    public var stepName: String {
        guard let step = coach.step else { return "Plan done" }
        return switch (step.part, step.kind) {
        case (.warmup, _): "Warm up walk"
        case (.cooldown, _): "Cool down walk"
        case (_, .walk): "Walk"
        case (_, .quick): "Strong"
        case (_, .run): "Run"
        }
    }

    /// Time left in this step, or the whole time once the plan is over.
    public var clock: String { move != nil ? Self.clock(moveLeft) : Self.clock(coach.step.map { $0.end - coach.elapsed } ?? coach.elapsed) }
    public var totalTime: String { Self.clock(coach.elapsed) }

    /// The one thing to read. The color never stands alone, for runners who can't tell colors apart.
    public var headline: String {
        if shouldEaseOff { return "Ease off" }
        if let move { return move.name }
        if let zone { return HeartZones.all[zone - 1].name }
        return coach.edges == nil ? feel.title : "Finding your heart rate"
    }

    public var hint: String? {
        if shouldEaseOff { return "Slow until you can chat" }
        if let move { return move.how }
        if coach.step == nil { return "Swipe right to finish" }
        if coach.edges == nil { return coach.step?.kind == .walk ? nil : "Effort \(feel.effort) out of 10" }
        return zone == nil ? "Keep your Watch snug" : nil
    }

    public var accessibilityLabel: String {
        [stepName, coach.step == nil ? nil : "\(clock) left", zone.map { "Zone \($0)" }, headline, heartRate.map { "\($0) beats per minute" }, hint].compactMap(\.self).joined(separator: ", ")
    }

    public static func clock(_ seconds: Double) -> String {
        let whole = max(0, Int(seconds.rounded(.up)))
        return whole >= 3600 ? String(format: "%d:%02d:%02d", whole / 3600, whole / 60 % 60, whole % 60) : String(format: "%d:%02d", whole / 60, whole % 60)
    }
}

/// A made-up minute that shows every color and plays both alerts. It records nothing.
public enum PracticeRun {
    /// The practice clock runs this many times faster than a real one.
    public static let speed = 6.0
    public static let edges = [136, 148, 160, 171]
    public static let run = PlannedRun(name: "Practice", warmup: 1, blocks: [Block([Segment(.run, 3), Segment(.walk, 1)]), Block([Segment(.run, 1)])], cooldown: 0.5)

    /// Climbs too high during the run, then comes back down.
    public static func rate(at elapsed: Double) -> Double {
        let points: [(Double, Double)] = [(0, 100), (60, 118), (110, 142), (150, 165), (180, 174), (215, 152), (240, 142), (300, 128), (360, 144), (390, 125)]
        guard let next = points.firstIndex(where: { $0.0 > elapsed }), next > 0 else { return points.last!.1 }
        let (a, b) = (points[next - 1], points[next])
        return a.1 + (b.1 - a.1) * (elapsed - a.0) / (b.0 - a.0)
    }
}
