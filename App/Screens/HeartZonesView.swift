import RunnerKit
import SwiftUI

/// The zones page as a sheet, opened from today's run.
struct HeartZonesView: View {
    let app: AppModel
    let run: PlannedRun?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            HeartZonesPage(app: app, run: run)
                .pageBackground()
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

/// How the run should feel comes first, then the runner's own heart rate ranges.
struct HeartZonesPage: View {
    let app: AppModel
    @State private var model: HeartZonesViewModel
    @State private var showsLesson = false
    init(app: AppModel, run: PlannedRun?) {
        self.app = app
        _model = State(initialValue: HeartZonesViewModel(app: app, run: run))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Headline(model.feel == nil ? "Your heart rate zones" : "How it should feel", size: 46)
                if let feel = model.feel { panel(feel) }
                if model.status == .ask { question }
                zones
                Button("Learn about zones") { showsLesson = true }.buttonStyle(.pill)
                Panel(spacing: 12) {
                    Text("Good to know").font(.headline)
                    ForEach(HeartZonesViewModel.honesty, id: \.self) { Label($0, systemImage: "circle.fill").labelStyle(BulletStyle()) }
                }
                if model.status == .byFeel {
                    Panel(spacing: 12) {
                        Text("You're going by feel").font(.headline)
                        Text("That's a great way to run. Ask your doctor before using heart rate ranges if any of this fits you:").foregroundStyle(Theme.textSoft)
                        Text(HeartZonesViewModel.caution)
                        Button("Show my heart rate ranges") { model.goByFeel(false) }.buttonStyle(.pill)
                    }
                } else if model.zones != nil {
                    Button("Hide the numbers and go by feel") { model.goByFeel(true) }.buttonStyle(.pill)
                }
                SourceList(sources: HeartZonesViewModel.sources)
            }
            .padding(20)
        }
        #if DEBUG
        .defaultScrollAnchor(UserDefaults.standard.string(forKey: "scroll") == "bottom" ? .bottom : .top)
        #endif
        .background { Theme.background.ignoresSafeArea() }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showsLesson) { LessonView(id: "heart-zones", app: app).presentationBackground { Theme.background } }
    }

    private func panel(_ feel: RunFeel) -> some View {
        Panel(spacing: 10) {
            Text(feel.title).font(.headline(32, relativeTo: .title)).foregroundStyle(Theme.gold)
            Text(feel.talk)
            Label("Effort out of 10: \(feel.effort)", systemImage: "gauge.with.needle").font(.subheadline.bold())
            if let range = model.range { Label(range, systemImage: "heart.fill").font(.subheadline.bold()).foregroundStyle(Theme.softPink) }
            if feel.zones == nil || model.zones != nil { Text(feel.note).font(.subheadline).foregroundStyle(Theme.textSoft) }
        }
    }

    private var question: some View {
        Panel(spacing: 12) {
            Text("Before we show your numbers").font(.headline)
            Text("Heart rate ranges can mislead you if any of this fits:").foregroundStyle(Theme.textSoft)
            Text(HeartZonesViewModel.caution)
            Button("None of these, show my ranges") { model.goByFeel(false) }.buttonStyle(.main)
            Button("I'd rather go by feel") { model.goByFeel(true) }.buttonStyle(.second)
            Text("Your answer stays on this iPhone. Only your ranges go to your own Watch.").font(.subheadline).foregroundStyle(Theme.textSoft)
        }
    }

    private var zones: some View {
        Panel(spacing: 14) {
            Text("The five zones").font(.headline)
            if let explanation = model.explanation { Text(explanation).font(.subheadline).foregroundStyle(Theme.textSoft) }
            ForEach(model.rows) { row in
                HStack(alignment: .top, spacing: 12) {
                    Text("\(row.zone.number)").font(.headline).foregroundStyle(Theme.ink)
                        .frame(width: 34, height: 34).background(Theme.zone(row.zone.number), in: .circle)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.zone.name).font(.headline)
                        if let range = row.range { Text(range.prefix(1).uppercased() + range.dropFirst()).font(.subheadline.bold()).foregroundStyle(Theme.gold) }
                        Text("\(row.zone.feel). Effort \(row.zone.effort).").font(.subheadline).foregroundStyle(Theme.textSoft)
                        if row.isForThisRun { Text("For today's run").font(.subheadline.bold()).foregroundStyle(Theme.teal) }
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}
