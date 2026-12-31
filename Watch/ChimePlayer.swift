import AVFAudio
import RunnerKit

/// Plays a chime over the runner's own music, in headphones only.
///
/// With Bluetooth headphones connected, watchOS drops the vibration of an app that isn't in front.
/// Without headphones the taps are enough, and a chime out loud would only bother other people.
/// It works the same whether music is playing or not.
actor ChimePlayer {
    static let shared = ChimePlayer()
    private var player: AVAudioPlayer?
    /// Counts chimes, so an older one never ends the session of a newer one.
    private var latest = 0

    func play(_ chime: Chime) async {
        latest += 1
        let mine = latest
        let session = AVAudioSession.sharedInstance()
        do {
            // Turns other audio down while ours plays, instead of stopping it.
            try session.setCategory(.playback, mode: .default, options: .duckOthers)
            try session.setActive(true)
            if await reachesHeadphones(session) {
                let player = try AVAudioPlayer(data: chime.wav)
                self.player = player
                player.play()
                try? await Task.sleep(for: .seconds(chime.seconds + 0.15))
            }
        } catch {
            // The taps still play, so a missing chime never stops a run.
        }
        guard mine == latest else { return }
        player = nil
        // Lets the music come back up.
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// Asked after the session is on, because that is when watchOS settles where sound goes.
    /// It can name the speaker first and switch a moment later, so this looks a few times.
    private func reachesHeadphones(_ session: AVAudioSession) async -> Bool {
        for _ in 0..<5 {
            if session.currentRoute.outputs.contains(where: { Self.headphones.contains($0.portType) }) { return true }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return false
    }

    private static let headphones: Set<AVAudioSession.Port> = [.bluetoothA2DP, .bluetoothLE, .bluetoothHFP, .headphones]
}
