import RunnerKit
import SwiftUI

struct RootView: View {
    let app: AppModel
    /// Rewards, sheets and alerts wait for the opening picture, so none of them shows up on top of it or gets missed.
    let isOpening: Bool

    var body: some View {
        ZStack {
            switch app.setupStep {
            case .goal: GoalView(app: app)
            case .about: AboutView(app: app)
            case .screening: ScreeningView(app: app)
            case .health: HealthChoiceView(app: app)
            case .start: StartingPointGate(app: app)
            case .done: MainTabs(app: app)
            }
            if !isOpening, let reward = app.rewards.first {
                RewardView(app: app, reward: reward).id(app.rewards.count).transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: app.rewards.count)
        .sheet(item: Binding(get: { isOpening ? nil : app.sheet }, set: { app.sheet = $0 })) { sheet in
            Group {
                switch sheet {
                case .checkIn: CheckInView(app: app)
                case .runFeedback: RunFeedbackView(app: app)
                case .shoes: ShoesView(app: app)
                case .racePath: RacePathView(app: app) { app.sheet = nil }
                case .race: RaceView(app: app)
                case .changeRun: ChangeRunView(app: app)
                case .getReady: GetReadyView(app: app)
                case .stretch: StretchView(app: app)
                case .strength: StrengthView(app: app)
                case .support: SupportView(app: app, topic: UserDefaults.standard.string(forKey: "topic").flatMap(SupportViewModel.Topic.init))
                case .recap(let day): RecapView(day: day, app: app)
                case .planSent(let run): PlanSentView(app: app, run: run)
                case .lesson(let id): LessonView(id: id, app: app)
                }
            }
            .presentationBackground { Theme.background }
        }
        .alert("Something to know", isPresented: Binding(get: { !isOpening && app.errorMessage != nil }, set: { if !$0 { app.errorMessage = nil } })) {
            Button("OK") {}
        } message: {
            Text(app.errorMessage ?? "")
        }
    }
}

struct MainTabs: View {
    let app: AppModel
    /// The launch argument "-tab progress" opens a tab directly, for screenshots.
    @State private var tab = UserDefaults.standard.string(forKey: "tab") ?? "today"

    var body: some View {
        TabView(selection: $tab) {
            Tab("Today", systemImage: "sun.max", value: "today") { TodayView(app: app) }
            Tab("Progress", systemImage: "chart.line.uptrend.xyaxis", value: "progress") { ProgressScreen(app: app) }
            Tab("Postcards", systemImage: "photo.on.rectangle", value: "postcards") { PostcardsView(app: app) }
            Tab("Learn", systemImage: "book", value: "learn") { LearnView(app: app) }
        }
    }
}
