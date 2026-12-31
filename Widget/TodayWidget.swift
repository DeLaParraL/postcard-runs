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
        // A small postcard: the plan, a picture in the corner and the stamps so far.
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 6) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(snapshot.title).font(.headline(25, relativeTo: .title2)).lineLimit(2).minimumScaleFactor(0.7)
                    Text(snapshot.detail).font(.caption.weight(.semibold)).foregroundStyle(Theme.textSoft).lineLimit(2).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
                Image(snapshot.kind == .run ? "scene-run-small" : "scene-rest-small").resizable().scaledToFill().frame(width: 52, height: 62).clipped().accessibilityHidden(true)
            }
            Spacer(minLength: 0)
            Text(snapshot.stampLine).font(.caption2.weight(.semibold))
            StampRow(stamps: snapshot.newestStamps, width: 24, spacing: 5)
        }
        .foregroundStyle(Theme.text)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .environment(\.colorScheme, .light)
        .containerBackground(for: .widget) { Theme.paper }
    }
}

extension TodaySnapshot {
    static let example = TodaySnapshot(day: Day(.now), title: "Run and walk", detail: "30 minutes", kind: .run, stamps: 3, isDone: false)
}
