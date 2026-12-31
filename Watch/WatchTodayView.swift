import RunnerKit
import SwiftUI

struct WatchTodayView: View {
    @Bindable var model: WatchModel

    @State private var showsAlerts = UserDefaults.standard.bool(forKey: "alerts")

    var body: some View {
        if let live = model.recorder.live {
            LiveRunView(recorder: model.recorder, live: live)
        } else {
            today
        }
    }

    private var today: some View {
        // Checks the date every minute, so yesterday's plan never stays on screen.
        TimelineView(.everyMinute) { timeline in
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    if let today = model.snapshot?.current(on: Day(timeline.date)) {
                        Text("Today").font(.footnote.bold()).foregroundStyle(Theme.gold)
                        Text(today.title).font(.headline(32)).fixedSize(horizontal: false, vertical: true)
                        Text(today.detail).font(.footnote).foregroundStyle(Theme.textSoft)
                        if today.run != nil { buttons(today.watch) }
                        StampRow(stamps: today.newestStamps, width: 27, spacing: 5).padding(.vertical, 4)
                    } else {
                        Text("Open the iPhone app once to get today's plan.")
                    }
                    // Here on rest days too, when there's time to learn them.
                    Button("Feel the alerts") { showsAlerts = true }.buttonStyle(WatchSecondButton())
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .sheet(isPresented: $showsAlerts) {
            AlertsView {
                showsAlerts = false
                model.recorder.practice()
            }
        }
        .alert("That didn't work", isPresented: Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })) {
            Button("OK") {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    @ViewBuilder private func buttons(_ guide: WatchGuide?) -> some View {
        // Recording here needs Apple Health, so a runner who said no to it only sees Apple's app.
        if let guide {
            Button(model.recorder.phase == .starting ? "Starting" : "Start run") { Task { await model.startRun() } }
                .buttonStyle(WatchMainButton()).disabled(model.recorder.phase != .idle)
            place
            if let hint = guide.hint { Text(hint).font(.footnote).foregroundStyle(Theme.textSoft) }
            Button("Use Apple's Workout app") { Task { await model.openWorkout() } }.buttonStyle(WatchSecondButton())
        } else {
            Button("Open Workout") { Task { await model.openWorkout() } }.buttonStyle(WatchMainButton())
            place
        }
    }

    private var place: some View {
        Button { model.onTreadmill.toggle() } label: {
            Label(model.onTreadmill ? "Treadmill" : "Outdoors", systemImage: model.onTreadmill ? "figure.run.treadmill" : "figure.run")
        }
        .buttonStyle(WatchSecondButton())
        .accessibilityHint("Switches between outdoors and treadmill")
    }
}
