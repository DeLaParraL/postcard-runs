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

    var body: some View {
        let timeline = OpeningTimeline(reduceMotion: reduceMotion)
        TimelineView(.animation(paused: start == nil)) { context in
            let time = held ?? start.map { context.date.timeIntervalSince($0) } ?? 0
            OpeningScene(frame: timeline.frame(at: time), scroll: reduceMotion ? 0.8 : max(time, 0))
        }
        .ignoresSafeArea()
        .contentShape(.rect)
        .onTapGesture(perform: onFinish)
        .accessibilityHidden(true)
        // iOS can start an app in the background, so the clock starts when the runner can see it.
        .task(id: phase) {
            guard held == nil else { return }
            // A picture says nothing to someone who listens to the screen, so VoiceOver goes straight to the app.
            if usesVoiceOver { return onFinish() }
            if phase == .active, start == nil {
                start = .now
                try? await Task.sleep(for: .seconds(timeline.length - OpeningTimeline.fadeOut))
            }
            // Also reached when something interrupts the opening, such as a phone call.
            if start != nil { onFinish() }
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
