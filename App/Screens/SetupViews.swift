import RunnerKit
import SwiftUI

struct GoalList: View {
    var current: Goal?
    let pick: (Goal) -> Void

    var body: some View {
        VStack(spacing: 12) {
            ForEach(Goal.allCases) { goal in
                ChoiceButton(title: goal.name, detail: goal.summary, symbol: symbol(goal), tint: tint(goal), isSelected: goal == current) { pick(goal) }
            }
        }
    }

    private func symbol(_ goal: Goal) -> String {
        switch goal {
        case .firstFiveK: "flag"
        case .getFitter: "heart"
        case .runFarther: "chart.line.uptrend.xyaxis"
        case .stayActive: "sun.max"
        }
    }

    private func tint(_ goal: Goal) -> Color {
        switch goal {
        case .firstFiveK: Theme.softPink
        case .getFitter: Theme.orange
        case .runFarther: Theme.teal
        case .stayActive: Theme.lilac
        }
    }
}

struct GoalView: View {
    let app: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Headline("What are you\nrunning toward?")
                Text("Pick one. You can change it any time.").foregroundStyle(Theme.textSoft)
                GoalList { app.choose($0) }
                SamplePicker()
            }
            .padding(20)
        }
        .defaultScrollAnchor(.bottom)
        .scrollBounceBehavior(.basedOnSize)
        .background { SceneBackground(name: "scene-run") }
    }
}

/// The questions that come before a first run.
struct ScreeningView: View {
    let app: AppModel
    @State private var isWorking = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Headline("Before your first run")
                Panel(spacing: 14) {
                    Text("Does any of this fit you?").font(.headline)
                    ForEach(["Heart, metabolic or kidney disease, including diabetes", "Chest pain, fainting or unusual breathlessness, at rest or when active", "Pregnant, or gave birth recently"], id: \.self) { item in
                        Label(item, systemImage: "circle.fill").labelStyle(BulletStyle())
                    }
                    Text("Your answer stays on this iPhone.").font(.subheadline).foregroundStyle(Theme.textSoft)
                }
                Text("Next, Apple Health will ask what this app can read. If you already run with your Watch, your past runs set your starting point. Your sleep and heart data shape each day's plan. It all stays on your iPhone.")
                    .font(.subheadline).foregroundStyle(Theme.textSoft)
                Button("None of these fit me") { finish(needsDoctor: false) }.buttonStyle(.main)
                Button("One or more fit me") { finish(needsDoctor: true) }.frame(maxWidth: .infinity, minHeight: 48)
            }
            .padding(20)
            .disabled(isWorking)
        }
        .pageBackground()
    }

    private func finish(needsDoctor: Bool) {
        isWorking = true
        Task { await app.finishScreening(needsDoctor: needsDoctor) }
    }
}

struct BulletStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            configuration.icon.font(.system(size: 7)).foregroundStyle(Theme.gold)
            configuration.title.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
