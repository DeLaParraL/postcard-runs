import RunnerKit
import SwiftUI

/// The run itself. Swipe right for pause and finish.
struct LiveRunView: View {
    let recorder: RunRecorder
    let live: LiveRunViewModel
    private enum Page { case controls, zone }
    @State private var page = Page.zone

    var body: some View {
        switch recorder.phase {
        case .stretching: StretchView(recorder: recorder)
        case .saving: ProgressView("Saving your run")
        case .saved: message("Run saved", "Open the app on your iPhone to say how it felt and collect your stamp.")
        case .failed(let reason): message("Something went wrong", reason)
        default:
            TabView(selection: $page) {
                RunControlsView(recorder: recorder, live: live) { page = .zone }.tag(Page.controls)
                ZoneColorView(live: live, isPaused: recorder.phase == .paused, isPractice: recorder.isPractice).tag(Page.zone)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .ignoresSafeArea()
        }
    }

    private func message(_ title: String, _ text: String) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text(title).font(.headline(32)).fixedSize(horizontal: false, vertical: true)
                Text(text).foregroundStyle(Theme.textSoft)
                Button("Done") { recorder.close() }.buttonStyle(WatchMainButton())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// The whole screen is the color of the zone, so half a second is enough. The zone's number and
/// name are always there too, because not everyone can tell the colors apart.
struct ZoneColorView: View {
    let live: LiveRunViewModel
    var isPaused = false
    var isPractice = false
    /// True with the wrist down, when Apple dims the screen and a bright fill would drain the battery.
    @Environment(\.isLuminanceReduced) private var isDimmed

    private var color: Color? { live.zone.map(Theme.zone) }
    private var isFilled: Bool { color != nil && !isDimmed }
    private var ink: Color { isFilled ? Theme.ink : (color ?? .white) }

    var body: some View {
        VStack(spacing: 0) {
            // A dark strip, so Apple's own clock in the corner stays readable on every color.
            Text((isPractice ? "Practice: " : "") + (isPaused ? "Paused" : live.stepName))
                .font(.system(.body, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(.white)
                .frame(maxWidth: 120, maxHeight: .infinity, alignment: .leading)
                .padding(.top, 10).padding(.leading, 20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 44).background(.black)
            zoneArea
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { if isFilled, let color { color } else { Color.black } }
        .overlay {
            if isDimmed, let color { RoundedRectangle(cornerRadius: 44).strokeBorder(color, lineWidth: 12) }
        }
        .ignoresSafeArea()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(live.accessibilityLabel)
    }

    private var zoneArea: some View {
        VStack(spacing: 0) {
            Text(live.clock).font(.system(.title3, weight: .bold)).monospacedDigit()
            Spacer(minLength: 0)
            if live.shouldEaseOff { Image(systemName: "arrow.down").font(.system(size: 30, weight: .black)) }
            else if let move = live.move { Image(systemName: move.symbol).font(.system(size: 34, weight: .bold)) }
            else if let zone = live.zone { Text("\(zone)").font(.custom("BarlowCondensed-Bold", fixedSize: 86)).padding(.vertical, -14) }
            Text(live.headline).font(.custom("BarlowCondensed-Bold", fixedSize: live.shouldEaseOff ? 54 : 36)).minimumScaleFactor(0.6)
            if let hint = live.hint { Text(hint).font(.footnote.weight(.semibold)) }
            Spacer(minLength: 0)
            HStack {
                if let rate = live.heartRate, let zone = live.zone {
                    Label("\(rate)", systemImage: "heart.fill")
                    if live.shouldEaseOff || live.move != nil { Text("Zone \(zone)") }
                }
            }
            .font(.system(.body, weight: .bold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(ink)
        .padding(.top, 6).padding(.bottom, 12).padding(.horizontal, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Four short stretches after the run. Skipping them costs nothing.
private struct StretchView: View {
    let recorder: RunRecorder

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                if let stretch = recorder.stretch {
                    Image(systemName: stretch.move.symbol).font(.system(size: 34, weight: .bold)).foregroundStyle(Theme.gold).accessibilityHidden(true)
                    Text(stretch.move.name).font(.headline(30)).fixedSize(horizontal: false, vertical: true)
                    Text(stretch.move.how).font(.footnote)
                    Text(LiveRunViewModel.clock(stretch.left)).font(.title2.bold()).monospacedDigit()
                }
                Text("Stop at a mild pull. It should never hurt.").font(.footnote).foregroundStyle(Theme.textSoft)
                Button("Save now") { recorder.save() }.buttonStyle(WatchSecondButton())
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
        }
    }
}

private struct RunControlsView: View {
    let recorder: RunRecorder
    let live: LiveRunViewModel
    let backToRun: () -> Void
    @State private var asksToFinish = false

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                HStack {
                    Text(live.totalTime)
                    if let kilometers = recorder.kilometers {
                        Spacer()
                        Text(Measurement(value: kilometers, unit: UnitLength.kilometers), format: .measurement(width: .abbreviated, usage: .road, numberFormatStyle: .number.precision(.fractionLength(2))))
                    }
                }
                .font(.headline).monospacedDigit()
                Button(recorder.phase == .paused ? "Keep going" : "Pause") {
                    recorder.togglePause()
                    backToRun()
                }
                .buttonStyle(WatchSecondButton())
                Button("Finish") { if recorder.isPractice { recorder.close() } else { asksToFinish = true } }.buttonStyle(WatchMainButton())
            }
            .padding(.top, 34).padding(.horizontal, 12)
        }
        .confirmationDialog("Finish this run?", isPresented: $asksToFinish) {
            Button("Save run") { recorder.save() }
            Button("Stretch, then save") { recorder.stretchThenSave() }
            Button("Delete run", role: .destructive) { recorder.discard() }
            Button("Not yet", role: .cancel) { backToRun() }
        }
    }
}

/// Teaches the two alerts before a run, when there's time to notice them.
struct AlertsView: View {
    let practice: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("Know your taps").font(.headline(30)).fixedSize(horizontal: false, vertical: true)
                Text("They work on silent too. With headphones on, you also hear a chime over your music.").font(.footnote).foregroundStyle(Theme.textSoft)
                Button("One: run or walk") { WristAlert.change(.run) }.buttonStyle(WatchSecondButton())
                Button("Three: ease off") { WristAlert.easeOff() }.buttonStyle(WatchSecondButton())
                Text("See it in a made-up run that takes about a minute.").font(.footnote).foregroundStyle(Theme.textSoft).padding(.top, 6)
                Button("Try a practice run", action: practice).buttonStyle(WatchMainButton())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct WatchMainButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(Theme.action, in: .capsule).opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct WatchSecondButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline).multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(Theme.plum, in: .capsule).opacity(configuration.isPressed ? 0.7 : 1)
    }
}
