import Foundation

/// One short move the Watch talks a runner through.
public struct GuidedMove: Equatable, Sendable {
    public var name: String
    public var how: String
    /// Apple's own symbol for it.
    public var symbol: String

    /// Moving ones, for the end of the warm-up walk when muscles are already warm.
    public static let warmUp = [
        GuidedMove(name: "March", how: "Knees up, arms swinging", symbol: "figure.walk"),
        GuidedMove(name: "Leg swings", how: "Hold on to something. Switch legs halfway", symbol: "figure.flexibility"),
        GuidedMove(name: "Easy lunges", how: "Small steps, knee over ankle", symbol: "figure.strengthtraining.functional"),
        GuidedMove(name: "Gentle twists", how: "Turn side to side, never force it", symbol: "figure.cooldown"),
    ]

    /// Holding ones, for after the run.
    public static let stretches = [
        GuidedMove(name: "Back of left thigh", how: "Heel on a low step, back flat", symbol: "figure.flexibility"),
        GuidedMove(name: "Back of right thigh", how: "Heel on a low step, back flat", symbol: "figure.flexibility"),
        GuidedMove(name: "Front of left thigh", how: "Hold on. Ankle toward your seat", symbol: "figure.cooldown"),
        GuidedMove(name: "Front of right thigh", how: "Hold on. Ankle toward your seat", symbol: "figure.cooldown"),
    ]

    /// Seconds for each one. The hospital guide in `Source.moves` holds stretches for 20 to 45 seconds.
    public static let seconds = 30.0

    /// Which move it is at this many seconds, and how long is left. Nil once they are all done.
    public static func at(_ elapsed: Double, in moves: [GuidedMove]) -> (move: GuidedMove, left: Double)? {
        let index = Int(elapsed / seconds)
        guard elapsed >= 0, moves.indices.contains(index) else { return nil }
        return (moves[index], Double(index + 1) * seconds - elapsed)
    }
}
