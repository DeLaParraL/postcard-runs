import Charts
import RunnerKit
import SwiftUI

struct ProgressScreen: View {
    private let app: AppModel
    @State private var model: ProgressViewModel
    @State private var vo2Max: VO2MaxViewModel
    @State private var shoes: ShoesViewModel
    @State private var showsVO2Max = false
    init(app: AppModel) {
        self.app = app
        _model = State(initialValue: ProgressViewModel(app: app))
        _vo2Max = State(initialValue: VO2MaxViewModel(app: app))
        _shoes = State(initialValue: ShoesViewModel(app: app))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Headline("Progress")
                VO2MaxCard(model: vo2Max)
                TapRow(symbol: "lungs.fill", tint: Theme.teal, text: "What it is, and how to build it", link: "Learn about VO2 max") { showsVO2Max = true }
                ThenAndNowCard(comparison: model.thenAndNow)
                Panel {
                    Text("Longest run without stopping").font(.subheadline).foregroundStyle(Theme.textSoft)
                    Text(model.longest).font(.headline(60))
                    if model.weeks.isEmpty {
                        Text("Your first run starts the chart.").foregroundStyle(Theme.textSoft)
                    } else {
                        chart
                    }
                }
                Panel {
                    Text("Where you are").font(.subheadline).foregroundStyle(Theme.textSoft)
                    Text(model.stage.name).font(.headline(34, relativeTo: .title))
                    Text(model.stage.summary).foregroundStyle(Theme.textSoft)
                }
                Panel {
                    Text(model.goalName).font(.headline)
                    GoalBar(goal: model.goal)
                    Text("Runs finished: \(model.runsFinished)").foregroundStyle(Theme.textSoft)
                }
                if let pair = shoes.pairs.first {
                    Text("Your shoes").font(.headline)
                    Button { app.sheet = .shoes } label: { ShoeCard(pair: pair, checkAt: shoes.firstCheckFraction, opens: true) }.buttonStyle(.plain)
                } else {
                    TapRow(symbol: "shoe.2.fill", text: "Know when your shoes are worth a look", link: shoes.hasPairs ? "Add your next pair" : "Add your running shoes") { app.sheet = .shoes }
                }
                if !model.recentRuns.isEmpty {
                    Text("Your latest runs").font(.headline)
                    ForEach(model.recentRuns, id: \.self) { day in
                        TapRow(symbol: "figure.run", tint: Theme.teal, text: day.longText, link: "See the recap") { app.sheet = .recap(day) }
                    }
                }
                Button("Feeling discouraged?") { app.openSupport() }.buttonStyle(.second)
            }
            .padding(20)
        }
        #if DEBUG
        .defaultScrollAnchor(UserDefaults.standard.string(forKey: "scroll") == "middle" ? .center : UserDefaults.standard.string(forKey: "scroll") == "bottom" ? .bottom : .top)
        #endif
        .pageBackground()
        .sheet(isPresented: $showsVO2Max) { VO2MaxView(app: app).presentationBackground { Theme.background } }
    }

    private var chart: some View {
        Chart {
            RuleMark(y: .value("Milestone", 30))
                .foregroundStyle(Theme.gold).lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 6]))
                .annotation(position: .top, alignment: .leading) { Text("30 minutes: the first big milestone").font(.caption).foregroundStyle(Theme.gold) }
            ForEach(model.weeks) { week in
                AreaMark(x: .value("Week", week.number), y: .value("Minutes", week.longestMinutes))
                    .foregroundStyle(LinearGradient(colors: [Theme.teal.opacity(0.45), .clear], startPoint: .top, endPoint: .bottom))
                LineMark(x: .value("Week", week.number), y: .value("Minutes", week.longestMinutes))
                    .foregroundStyle(Theme.teal).lineStyle(StrokeStyle(lineWidth: 4, lineCap: .round))
            }
            if let last = model.weeks.last {
                PointMark(x: .value("Week", last.number), y: .value("Minutes", last.longestMinutes)).foregroundStyle(.white).symbolSize(90)
            }
        }
        .chartXScale(domain: 1...max(9, model.weeks.count))
        .chartYScale(domain: 0...max(36, (model.weeks.map(\.longestMinutes).max() ?? 0) * 1.2))
        .chartXAxisLabel("Week").chartYAxisLabel("Minutes")
        .frame(height: 210)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.chartDescription)
    }
}

struct LearnView: View {
    let app: AppModel
    @State private var model: LearnViewModel
    init(app: AppModel) {
        self.app = app
        _model = State(initialValue: LearnViewModel(app: app))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Headline("Learn")
                Text(model.suggestedNote).foregroundStyle(Theme.textSoft)
                row(model.suggested, height: 210)
                Text("Saved lessons").font(.headline).padding(.top, 8)
                if model.saved.isEmpty { Text("Lessons you finish stay here.").foregroundStyle(Theme.textSoft) }
                ForEach(model.saved) { row($0, height: 150) }
            }
            .padding(20)
        }
        .pageBackground()
    }

    private func row(_ lesson: Lesson, height: CGFloat) -> some View {
        Button { app.sheet = .lesson(id: lesson.id) } label: {
            PostcardImage(art: lesson.art, description: "", height: height)
                .accessibilityHidden(true)
                .overlay(alignment: .bottomLeading) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(lesson.title).font(.headline(27, relativeTo: .title2))
                        Text(lesson.summary).font(.subheadline)
                    }
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.leading)
                    .padding(16).padding(.top, 40)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(LinearGradient(colors: [.clear, Theme.night.opacity(0.8), Theme.night.opacity(0.95)], startPoint: .top, endPoint: .bottom))
                    .clipShape(.rect(cornerRadius: 16))
                }
        }
        .buttonStyle(.plain)
    }
}
