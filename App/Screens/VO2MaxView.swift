import Charts
import RunnerKit
import SwiftUI

/// The number, how it is moving, and a chart once there is something to draw.
struct VO2MaxCard: View {
    let model: VO2MaxViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("VO2 max", systemImage: "lungs.fill").font(.headline).foregroundStyle(Theme.teal)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 14) { number }
                VStack(alignment: .leading, spacing: 6) { number }
            }
            Text(model.explanation).font(.subheadline).foregroundStyle(Theme.textSoft)
            if model.readings.count > 1 { chart }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [Theme.teal.opacity(0.26), Theme.plum.opacity(0.9), Theme.pink.opacity(0.24)], startPoint: .topLeading, endPoint: .bottomTrailing), in: .rect(cornerRadius: 26))
        .overlay { RoundedRectangle(cornerRadius: 26).strokeBorder(LinearGradient(colors: [Theme.teal.opacity(0.7), .white.opacity(0.12)], startPoint: .topLeading, endPoint: .bottomTrailing)) }
    }

    @ViewBuilder private var number: some View {
        Text(model.score).font(.headline(model.hasScore ? 84 : 44)).foregroundStyle(.white)
        Label(model.status, systemImage: model.isImproving ? "arrow.up.right" : "waveform.path.ecg")
            .font(.subheadline.bold()).foregroundStyle(model.isImproving ? Theme.ink : .white)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(model.isImproving ? AnyShapeStyle(Theme.teal) : AnyShapeStyle(.white.opacity(0.16)), in: .capsule)
    }

    private var chart: some View {
        Chart {
            ForEach(model.readings) { point in
                PointMark(x: .value("Day", point.day.date), y: .value("Estimate", point.value))
                    .foregroundStyle(.white.opacity(0.35)).symbolSize(26)
            }
            ForEach(model.line) { point in
                LineMark(x: .value("Day", point.day.date), y: .value("Four-week middle", point.value))
                    .interpolationMethod(.monotone)
                    .foregroundStyle(Theme.teal).lineStyle(StrokeStyle(lineWidth: 4, lineCap: .round))
            }
        }
        .chartYScale(domain: model.chartRange)
        .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisValueLabel(format: .dateTime.month(.abbreviated)) } }
        .chartYAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisGridLine().foregroundStyle(.white.opacity(0.12)); AxisValueLabel() } }
        .environment(\.timeZone, TimeZone(secondsFromGMT: 0)!)
        .frame(height: 170)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.chartDescription)
    }
}

/// Everything about VO2 max in one place.
struct VO2MaxView: View {
    let app: AppModel
    @State private var model: VO2MaxViewModel
    @State private var showsWeeks = false
    @State private var lesson: Lesson?
    @Environment(\.dismiss) private var dismiss
    init(app: AppModel) {
        self.app = app
        _model = State(initialValue: VO2MaxViewModel(app: app))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Headline("Your engine", size: 52)
                    Text("VO2 max is how much oxygen your body can use when it works its hardest.")
                    VO2MaxCard(model: model)
                    Panel(spacing: 10) {
                        Text("Where you are").font(.headline)
                        Text(model.now)
                        if let minutes = model.minutesThisWeek { Text(minutes).font(.subheadline).foregroundStyle(Theme.gold) }
                    }
                    plan
                    bullets("Why it matters", VO2MaxViewModel.whyItMatters, note: VO2MaxViewModel.whyHonesty)
                    bullets("How to build it", VO2MaxViewModel.howToBuild)
                    Text("Learn more").font(.headline)
                    ForEach(model.lessons) { lesson in
                        TapRow(symbol: "book.fill", text: lesson.title, link: lesson.summary) { self.lesson = lesson }
                    }
                    Panel { Label(VO2MaxViewModel.accuracy, systemImage: "applewatch") }
                    SourceList(sources: model.sources)
                    Text("This is wellness guidance, not medical advice. Check with a doctor before making health decisions.")
                        .font(.footnote).foregroundStyle(Theme.textSoft)
                }
                .padding(20)
            }
            #if DEBUG
            .defaultScrollAnchor(UserDefaults.standard.string(forKey: "scroll") == "bottom" ? .bottom : UserDefaults.standard.string(forKey: "scroll") == "middle" ? .center : .top)
            #endif
            .sheet(item: $lesson) { LessonView(id: $0.id, app: app).presentationBackground { Theme.background } }
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private var plan: some View {
        Panel(spacing: 12) {
            DisclosureGroup(isExpanded: $showsWeeks) {
                WeekList(weeks: model.weeks)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("The 12-week plan").font(.headline).foregroundStyle(.white)
                    Text("From 6 x 1 minute up to 4 x 4 minutes").font(.subheadline).foregroundStyle(Theme.textSoft)
                }
            }
            if !model.isMyGoal {
                Button("Make this my goal") { app.choose(.getFitter) }.buttonStyle(.main)
            }
        }
    }

    private func bullets(_ title: String, _ lines: [String], note: String? = nil) -> some View {
        Panel(spacing: 12) {
            Text(title).font(.headline)
            ForEach(lines, id: \.self) { Label($0, systemImage: "circle.fill").labelStyle(BulletStyle()) }
            if let note { Text(note).font(.subheadline).foregroundStyle(Theme.textSoft) }
        }
    }
}
