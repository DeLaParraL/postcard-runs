import Charts
import RunnerKit
import SwiftUI

struct ProgressScreen: View {
    private let app: AppModel
    @State private var model: ProgressViewModel
    init(app: AppModel) { self.app = app; _model = State(initialValue: ProgressViewModel(app: app)) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Headline("Progress")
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
                    Text("Fitness score (VO2 max)").font(.subheadline).foregroundStyle(Theme.textSoft)
                    Text(model.fitnessScore).font(.headline(40, relativeTo: .title))
                    Text(model.fitnessExplanation).foregroundStyle(Theme.textSoft)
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
                Button("Feeling discouraged?") { app.openSupport() }.buttonStyle(.second)
            }
            .padding(20)
        }
        .pageBackground()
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

struct PostcardsView: View {
    @State private var model: PostcardsViewModel
    init(app: AppModel) { _model = State(initialValue: PostcardsViewModel(app: app)) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Headline("Postcards")
                if let newest = model.earned.first {
                    VStack(alignment: .leading, spacing: 6) {
                        PostcardImage(art: newest.art, description: newest.artDescription, height: 230)
                        Text(newest.name).font(.headline(32, relativeTo: .title))
                        Text(newest.how).font(.subheadline).foregroundStyle(Theme.textSoft)
                    }
                } else {
                    Text("Five stamps earn a postcard. So does each big first.").foregroundStyle(Theme.textSoft)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 14, alignment: .top)], alignment: .leading, spacing: 18) {
                    ForEach(model.earned.dropFirst()) { cell($0, isEarned: true) }
                    ForEach(model.upcoming) { cell($0, isEarned: false) }
                }
            }
            .padding(20)
        }
        .pageBackground()
    }

    private func cell(_ card: Postcard, isEarned: Bool) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            PostcardImage(art: card.art, description: isEarned ? card.artDescription : "Not earned yet", height: 112)
                .saturation(isEarned ? 1 : 0.2).opacity(isEarned ? 1 : 0.3)
                .overlay { if !isEarned { Image(systemName: "lock.fill").font(.title2).accessibilityHidden(true) } }
            Text(card.name).font(.headline(22, relativeTo: .headline)).foregroundStyle(isEarned ? .white : Theme.gold)
            Text(card.how).font(.caption).foregroundStyle(Theme.textSoft)
        }
        .accessibilityElement(children: .combine)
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
