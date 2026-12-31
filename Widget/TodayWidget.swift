import RunnerKit
import SwiftUI
import WidgetKit

@main
struct PostcardRunsWidgets: WidgetBundle {
    var body: some Widget { TodayWidget() }
}

struct TodayEntry: TimelineEntry {
    let date: Date
    let snapshot: TodaySnapshot
}

/// Hands iOS two snapshots: one for now and one for midnight, when today's plan stops being true.
struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry { TodayEntry(date: .now, snapshot: .example) }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : entry(at: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let calendar = Calendar.current
        let midnight = calendar.startOfDay(for: calendar.date(byAdding: .day, value: 1, to: .now) ?? .now)
        completion(Timeline(entries: [entry(at: .now), entry(at: midnight)], policy: .atEnd))
    }

    private func entry(at date: Date) -> TodayEntry {
        let day = Day(date)
        let saved = SharedStorage.read() ?? TodaySnapshot(day: day.adding(-1), title: "", detail: "", kind: .rest, stamps: 0, isDone: false)
        return TodayEntry(date: date, snapshot: saved.current(on: day))
    }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: SharedStorage.widgetKind, provider: TodayProvider()) { entry in
            TodayWidgetView(snapshot: entry.snapshot)
        }
        .configurationDisplayName("Today")
        .description("Today's plan and your stamps.")
        .supportedFamilies([.systemSmall])
    }
}

struct TodayWidgetView: View {
    let snapshot: TodaySnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(snapshot.title).font(.headline(28, relativeTo: .title2)).lineLimit(2).minimumScaleFactor(0.7)
            Text(snapshot.detail).font(.caption.weight(.semibold)).lineLimit(2)
            Spacer(minLength: 0)
            Text(snapshot.stampLine).font(.caption2.weight(.semibold))
            StampRow(filled: snapshot.stamps, gold: snapshot.gold ?? [], width: 24, spacing: 5)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .containerBackground(for: .widget) {
            Image(snapshot.kind == .run ? "scene-run-small" : "scene-rest-small").resizable().scaledToFill()
                .overlay(LinearGradient(colors: [Theme.night.opacity(0.35), Theme.night.opacity(0.92)], startPoint: .top, endPoint: .bottom))
        }
    }
}

extension TodaySnapshot {
    static let example = TodaySnapshot(day: Day(.now), title: "Run and walk", detail: "30 minutes", kind: .run, stamps: 3, isDone: false)
}
