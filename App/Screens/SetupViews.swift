import RunnerKit
import SwiftUI

struct GoalList: View {
    var current: Goal?
    let pick: (Goal) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Goal.Group.allCases) { group in
                Text(group.name).font(.subheadline.bold()).foregroundStyle(Theme.gold).padding(.top, 6).accessibilityAddTraits(.isHeader)
                ForEach(group.goals) { goal in
                    ChoiceButton(title: goal.name, detail: goal.summary, symbol: symbol(goal), tint: tint(group), isSelected: goal == current) { pick(goal) }
                }
            }
        }
    }

    private func symbol(_ goal: Goal) -> String {
        switch goal {
        case .comfortable: "figure.run"
        case .feelBetter: "sun.max"
        case .firstFiveK: "flag"
        case .tenK: "flag.2.crossed"
        case .halfMarathon: "medal"
        case .marathon: "trophy"
        case .getFitter: "lungs"
        case .runFarther: "chart.line.uptrend.xyaxis"
        }
    }

    private func tint(_ group: Goal.Group) -> Color {
        switch group {
        case .gentle: Theme.lilac
        case .distance: Theme.softPink
        case .improve: Theme.teal
        }
    }
}

struct GoalView: View {
    let app: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                PostcardImage(art: "today-sunset-run", description: "", height: 210).postcardEdge(10).accessibilityHidden(true)
                Headline("What are you\nrunning toward?")
                Text("Pick one. You can change it any time.").foregroundStyle(Theme.textSoft)
                GoalList { app.choose($0) }
                SamplePicker()
            }
            .padding(20)
        }
        .defaultScrollAnchor(UserDefaults.standard.string(forKey: "scroll") == "bottom" ? .bottom : .top)
        .scrollBounceBehavior(.basedOnSize)
        .pageBackground()
    }
}

/// Age and sex or gender, with what each answer changes beside it.
struct AboutView: View {
    let app: AppModel
    /// Set when opened from settings, where answers already exist.
    var onSave: (() -> Void)?
    @State private var birthYear: Int?
    @State private var answer: AboutRunner.Answer?
    @State private var moreRecovery: Bool
    private let thisYear = Calendar(identifier: .gregorian).component(.year, from: .now)

    init(app: AppModel, onSave: (() -> Void)? = nil) {
        self.app = app
        self.onSave = onSave
        _birthYear = State(initialValue: app.state.log.about?.birthYear)
        _answer = State(initialValue: app.state.log.about?.answer)
        _moreRecovery = State(initialValue: app.state.log.moreRecovery ?? false)
    }

    private var isComplete: Bool { birthYear != nil && answer != nil }
    private var isFiftyOrOver: Bool { birthYear.map { thisYear - $0 >= app.state.engine.settings.suggestMoreRecoveryAge } ?? false }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Headline("About you")
                Text("This app is for adults 18 and over. Your answers stay on this iPhone.").foregroundStyle(Theme.textSoft)
                Panel(spacing: 8) {
                    HStack {
                        Text("Year you were born").font(.headline)
                        Spacer()
                        Picker("Year you were born", selection: $birthYear) {
                            Text("Choose").tag(Int?.none)
                            ForEach((thisYear - 100...thisYear - 18).reversed(), id: \.self) { Text(String($0)).tag(Int?.some($0)) }
                        }
                        .labelsHidden()
                    }
                    Text("Your age helps work out your heart rate zones and changes some advice, such as when to add balance work. It doesn't change how far you run.").font(.subheadline).foregroundStyle(Theme.textSoft)
                }
                Panel(spacing: 10) {
                    Text("Your sex or gender").font(.headline)
                    Text("Your running plan is the same whatever you choose. Research on some injuries compares female and male bodies, so your answer only changes which health tips come first. That part is based on biological sex, not gender identity.")
                        .font(.subheadline).foregroundStyle(Theme.textSoft)
                    ForEach(AboutRunner.Answer.allCases) { choice in option(choice) }
                    Text("Everyone can read every tip.").font(.subheadline).foregroundStyle(Theme.textSoft)
                }
                Panel(spacing: 8) {
                    Toggle(isOn: $moreRecovery) { Text("Give me more recovery").font(.headline) }
                    Text("One fewer run a week, and easier weeks more often." + (isFiftyOrOver ? " Many runners over 50 like this. It's up to you." : ""))
                        .font(.subheadline).foregroundStyle(Theme.textSoft)
                }
                Button(onSave == nil ? "Continue" : "Save") {
                    guard let birthYear, let answer else { return }
                    app.setMoreRecovery(moreRecovery)
                    app.tellAbout(AboutRunner(birthYear: birthYear, answer: answer))
                    onSave?()
                }
                .buttonStyle(.main)
                .disabled(!isComplete)
                .opacity(isComplete ? 1 : 0.5)
            }
            .padding(20)
        }
        .pageBackground()
    }

    private func option(_ choice: AboutRunner.Answer) -> some View {
        Button { answer = choice } label: {
            HStack {
                Text(choice.name)
                Spacer()
                Image(systemName: answer == choice ? "checkmark.circle.fill" : "circle").foregroundStyle(answer == choice ? Theme.teal : Theme.textSoft)
            }
            .frame(minHeight: 44).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(answer == choice ? .isSelected : [])
    }
}

/// The questions that come before a first run.
struct ScreeningView: View {
    let app: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Headline("Before your first run")
                Panel(spacing: 14) {
                    Text("Does any of this fit you?").font(.headline)
                    ForEach(["Heart disease, a heart rhythm problem, diabetes or kidney disease", "Chest pain, fainting or unusual breathlessness, at rest or when active", "Pregnant, or gave birth recently"], id: \.self) { item in
                        Label(item, systemImage: "circle.fill").labelStyle(BulletStyle())
                    }
                    Text("Your answer stays on this iPhone.").font(.subheadline).foregroundStyle(Theme.textSoft)
                }
                Button("None of these fit me") { app.finishScreening(needsDoctor: false) }.buttonStyle(.main)
                Button("One or more fit me") { app.finishScreening(needsDoctor: true) }.buttonStyle(.second)
            }
            .padding(20)
        }
        .pageBackground()
    }
}

/// Says what the app reads and why, before Apple's own permission sheet.
/// Declining is a full choice: the app then never opens Apple Health.
struct HealthChoiceView: View {
    let app: AppModel
    @State private var isWorking = false
    @State private var showsPrivacy = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Headline("Your data,\nyour choice")
                Text("With your permission, this app reads from Apple Health. It never adds or changes anything there.")
                HealthUses()
                Panel(spacing: 12) {
                    Text("What happens to it").font(.headline)
                    ForEach(["Your health readings stay on your iPhone and Watch.", "They are never sold, shared or used for ads.", "You can stop sharing at any time."], id: \.self) { item in
                        Label(item, systemImage: "circle.fill").labelStyle(BulletStyle())
                    }
                    Button("Read the privacy policy") { showsPrivacy = true }.buttonStyle(.pill)
                }
                Text("Next, Apple will ask which kinds of data you want to share. You can turn on all, some or none.")
                    .font(.subheadline).foregroundStyle(Theme.textSoft)
                Button("Continue") { choose(true) }.buttonStyle(.main)
                Button("Use the app without Apple Health") { choose(false) }.buttonStyle(.second)
                Text("Without it you still get a plan, lessons, stamps and postcards. You'll tell the app how you slept and when you finish a run.")
                    .font(.subheadline).foregroundStyle(Theme.textSoft)
            }
            .padding(20)
            .disabled(isWorking)
        }
        #if DEBUG
        .defaultScrollAnchor(UserDefaults.standard.string(forKey: "scroll") == "bottom" ? .bottom : .top)
        #endif
        .pageBackground()
        .sheet(isPresented: $showsPrivacy) { NavigationStack { PrivacyView() }.presentationBackground { Theme.background } }
    }

    private func choose(_ uses: Bool) {
        isWorking = true
        Task { await app.chooseHealth(uses) }
    }
}

/// Every kind of data the app reads, each with its use. Keep this in step with HealthKitReader.
struct HealthUses: View {
    private let uses = [
        ("figure.run", "Workouts, steps and distance", "Find your starting point, see finished runs and keep your longest run from growing too fast."),
        ("bed.double", "Sleep", "Suggest an easier day after a short night."),
        ("heart", "Resting heart rate and heart rate variability", "Notice when your body may need rest, and work out your own heart rate zones."),
        ("waveform.path.ecg", "Heart rate during runs", "Show how hard your heart worked on each run, and how that changes over time."),
        ("lungs", "VO2 max", "Show how your fitness changes over time."),
        ("timer", "Exercise minutes", "Show how active your week was."),
    ]

    var body: some View {
        Panel(spacing: 16) {
            Text("What it reads, and why").font(.headline)
            ForEach(uses, id: \.1) { symbol, name, use in
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: symbol).foregroundStyle(Theme.gold).frame(width: 28).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(name).font(.subheadline.bold())
                        Text(use).font(.subheadline).foregroundStyle(Theme.textSoft)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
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
