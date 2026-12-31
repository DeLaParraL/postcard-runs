import RunnerKit
import SwiftUI

/// Plays once each time the app starts fresh, on top of the real screens, which load behind it.
/// It never waits for them, a tap skips it, and coming back to an open app doesn't show it again.
struct OpeningView: View {
    let onFinish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var usesVoiceOver
    @Environment(\.scenePhase) private var phase
    @State private var start: Date?

    private func note(_ t: String) { FileHandle.standardError.write(Data("OPENING \(Date().timeIntervalSince1970) \(t)\n".utf8)) }
    var body: some View {
        let timeline = OpeningTimeline(reduceMotion: reduceMotion)
        TimelineView(.animation(paused: start == nil)) { context in
            let time = held ?? start.map { context.date.timeIntervalSince($0) } ?? 0
            let _ = note("frame \(time)")
            OpeningScene(frame: timeline.frame(at: time), scroll: reduceMotion ? 0.8 : max(time, 0))
        }
        .ignoresSafeArea()
        .contentShape(.rect)
        .onTapGesture(perform: onFinish)
        .accessibilityHidden(true)
        // iOS can start an app in the background, so the clock starts when the runner can see it.
        .onChange(of: phase, initial: true) { note("phase \(phase)"); play(for: timeline.length - OpeningTimeline.fadeOut) }
    }

    /// Once started it always runs to the end. The phase can flicker while an app opens, and that must not cut it short.
    private func play(for seconds: Double) {
        guard held == nil, start == nil else { return }
        // A picture says nothing to someone who listens to the screen, so VoiceOver goes straight to the app.
        if usesVoiceOver { return onFinish() }
        guard phase == .active else { return }
        start = .now
        Task {
            try? await Task.sleep(for: .seconds(seconds))
            note("finish")
            onFinish()
        }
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
