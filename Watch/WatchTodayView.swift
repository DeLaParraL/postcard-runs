import RunnerKit
import SwiftUI

struct WatchTodayView: View {
    @Bindable var model: WatchModel

    var body: some View {
        // Checks the date every minute, so yesterday's plan never stays on screen.
        TimelineView(.everyMinute) { timeline in
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    if let today = model.snapshot?.current(on: Day(timeline.date)) {
                        Text("Today").font(.footnote.bold()).foregroundStyle(Theme.gold)
                        Text(today.title).font(.headline(32)).fixedSize(horizontal: false, vertical: true)
                        Text(today.detail).font(.footnote).foregroundStyle(Theme.textSoft)
                        StampRow(filled: today.stamps, gold: today.gold ?? [], width: 27, spacing: 5).padding(.vertical, 4)
                        if today.run != nil {
                            Button { Task { await model.openWorkout() } } label: {
                                Text("Open Workout").font(.headline).foregroundStyle(Theme.ink)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .background(Theme.action, in: .capsule)
                            }
                            .buttonStyle(.plain)
                        }
                    } else {
                        Text("Open the iPhone app once to get today's plan.")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .alert("Couldn't open", isPresented: Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })) {
            Button("OK") {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }
}
