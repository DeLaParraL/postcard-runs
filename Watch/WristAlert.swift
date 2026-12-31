import RunnerKit
import WatchKit

/// The things a wrist tap can mean. The two used while running differ in rhythm, not just in style, because rhythm
/// is what people notice while moving, and it works when the Watch is on silent.
/// Apple plays a sound along with each one when the Watch isn't on silent, and `ChimePlayer` adds
/// a chime with the same rhythm for a runner wearing headphones.
@MainActor enum WristAlert {
    /// One alert: time to run or walk.
    static func change(_ kind: Segment.Kind?) {
        chime(.change)
        WKInterfaceDevice.current().play(kind == .run || kind == .quick ? .start : .stop)
    }

    /// Three in a row: slow down. Health pauses heart rate readings while the Watch taps, so it stays this short.
    static func easeOff() {
        chime(.easeOff)
        Task {
            for _ in 0..<3 {
                WKInterfaceDevice.current().play(.directionUp)
                try? await Task.sleep(for: .seconds(Chime.beat))
            }
        }
    }

    private static func chime(_ chime: Chime) { Task { await ChimePlayer.shared.play(chime) } }

    static func play(_ cue: RunCoach.Cue) {
        switch cue {
        case .easeOff: easeOff()
        case .change(let kind): change(kind)
        case .move: WKInterfaceDevice.current().play(.click)
        }
    }
}
