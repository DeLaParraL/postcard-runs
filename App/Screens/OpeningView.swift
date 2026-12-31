import RunnerKit
import SwiftUI

/// Plays once each time the app starts fresh, on top of the real screens, which load behind it.
/// It never waits for them, a tap skips it, and coming back to an open app doesn't show it again.
struct OpeningView: View {
    let onFinish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var usesVoiceOver
    @Environment(\.scenePhase) private var phase
    @State private var clock = OpeningClock()
    @State private var isPlaying = false
    @State private var isFinished = false

    var body: some View {
        let timeline = OpeningTimeline(reduceMotion: reduceMotion), time = held ?? clock.elapsed
        TimelineView(.animation(paused: !isPlaying)) { context in
            OpeningScene(frame: timeline.frame(at: time), scroll: reduceMotion ? 0.8 : time)
                .onChange(of: context.date) { _, now in
                    clock.tick(now)
                    if clock.elapsed >= timeline.length - OpeningTimeline.fadeOut { finish() }
                }
        }
        .ignoresSafeArea()
        .contentShape(.rect)
        .onTapGesture(perform: finish)
        .accessibilityHidden(true)
        // iOS can start an app in the background, so it plays once the runner can see it.
        .onChange(of: phase, initial: true) {
            guard held == nil, !isPlaying else { return }
            // A picture says nothing to someone who listens to the screen, so VoiceOver goes straight to the app.
            if usesVoiceOver { return finish() }
            guard phase == .active else { return }
            isPlaying = true
            // Whatever happens to the frames, the app is never covered for longer than this.
            Task {
                try? await Task.sleep(for: .seconds(3))
                finish()
            }
        }
    }

    private func finish() {
        guard !isFinished else { return }
        isFinished = true
        onFinish()
    }

    /// The launch argument "-opening 0.8" stops at that second, for screenshots.
    private var held: Double? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "opening").flatMap(Double.init)
        #else
        nil
        #endif
    }
}
