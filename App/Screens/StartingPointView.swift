import RunnerKit
import SwiftUI

/// Waits for Apple Health, then shows the runner where they already are.
struct StartingPointGate: View {
    let app: AppModel
    @State private var isTrying = false

    var body: some View {
        if let start = app.startingPoint {
            StartingPointView(start: start, app: app)
        } else if app.couldNotReadHealth, !isTrying {
            VStack(alignment: .leading, spacing: 16) {
                Headline("Apple Health\ndidn't answer")
                Text("Your past runs couldn't be read just now. Try again, or start from the beginning.").foregroundStyle(Theme.textSoft)
                Button("Try again") {
                    isTrying = true
                    Task {
                        await app.refresh()
                        isTrying = false
                    }
                }.buttonStyle(.main)
                Button("Start from the beginning") { app.beginWithoutHealth() }.buttonStyle(.second)
            }
            .padding(20)
            .frame(maxHeight: .infinity)
            .pageBackground()
        } else {
            VStack(spacing: 16) {
                ProgressView().controlSize(.large)
                Text("Looking at your past runs").font(.headline)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .pageBackground()
        }
    }
}

struct StartingPointView: View {
    @State private var model: StartingPointViewModel
    @State private var showsPostcards = false
    @State private var picksGoal = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(start: StartingPoint, app: AppModel) {
        _model = State(initialValue: StartingPointViewModel(start: start, app: app))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                PostcardImage(art: "today-sunrise-run", description: "", height: 190).postcardEdge(10).accessibilityHidden(true)
                Headline(model.title)
                Text(model.explanation)
                if !model.postcards.isEmpty { postcards }
                if !model.facts.isEmpty { facts }
                goal
                if let run = model.nextRun {
                    Panel {
                        Text("Your next run").font(.subheadline).foregroundStyle(Theme.textSoft)
                        Text(run).font(.headline(30, relativeTo: .title))
                        if model.knowsRecovery {
                            Text("Your sleep and heart rate decide whether today is the day for it.").foregroundStyle(Theme.textSoft)
                        }
                    }
                }
                Button("Start here") { model.begin(.suggested) }.buttonStyle(.main).padding(.top, 4)
                if model.canStartEasier { other("Start a little easier", .easier) }
                if model.canSkipAhead { other("I can already run 30 minutes", .canRunThirty) }
            }
            .padding(20)
        }
        .defaultScrollAnchor(UserDefaults.standard.string(forKey: "scroll") == "bottom" ? .bottom : .top)
        .pageBackground()
        .sheet(isPresented: $picksGoal) {
            ScrollView {
                GoalList(current: model.currentGoal) {
                    model.choose($0)
                    picksGoal = false
                }.padding(20)
            }
            .presentationBackground { Theme.background }
        }
        .onAppear { withAnimation(reduceMotion ? nil : .spring(duration: 0.7, bounce: 0.35).delay(0.3)) { showsPostcards = true } }
    }

    private func other(_ title: String, _ choice: StartingPoint.Choice) -> some View {
        Button(title) { model.begin(choice) }.buttonStyle(.second)
    }

    /// Postcards for past firsts, dealt out one after another.
    private var postcards: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(model.postcards.count == 1 ? "You've already earned a postcard" : "You've already earned \(model.postcards.count) postcards").font(.headline)
            ScrollView(.horizontal) {
                HStack(spacing: 12) {
                    ForEach(Array(model.postcards.reversed().enumerated()), id: \.element.id) { index, card in
                        VStack(alignment: .leading, spacing: 4) {
                            PostcardImage(art: card.art, description: card.artDescription, height: 104)
                            Text(card.name).font(.headline(20, relativeTo: .headline))
                            Text(card.how).font(.caption).foregroundStyle(Theme.textSoft)
                        }
                        .frame(width: 160, alignment: .leading)
                        .accessibilityElement(children: .combine)
                        .rotationEffect(.degrees(showsPostcards ? 0 : 8))
                        .offset(x: showsPostcards ? 0 : 60 + Double(index) * 40)
                        .opacity(showsPostcards ? 1 : 0)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
        }
    }

    private var facts: some View {
        Panel(spacing: 14) {
            Text("What your Watch already knows").font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 135), alignment: .topLeading)], alignment: .leading, spacing: 16) {
                ForEach(model.facts) { fact in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(fact.name).font(.subheadline).foregroundStyle(Theme.textSoft)
                        Text(fact.value).font(.headline(34, relativeTo: .title))
                        Text(fact.note).font(.caption).foregroundStyle(Theme.textSoft)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private var goal: some View {
        Panel {
            Text(model.goalName).font(.headline)
            GoalBar(goal: model.goal)
            if model.hasReachedGoal { Button("Pick your next goal") { picksGoal = true }.buttonStyle(.pill) }
        }
    }
}

/// Goal progress in words, with a bar when there is something fair to measure.
struct GoalBar: View {
    let goal: GoalProgress
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(goal.line).font(.subheadline).foregroundStyle(Theme.textSoft)
            if let fraction = goal.fraction {
                Capsule().fill(Theme.text.opacity(0.14)).frame(height: 10)
                    .overlay(alignment: .leading) {
                        GeometryReader { space in
                            Capsule().fill(Theme.action).frame(width: fraction == 0 ? 0 : max(10, space.size.width * fraction))
                        }
                    }
                    .accessibilityElement()
                    .accessibilityLabel("Progress toward your goal")
                    .accessibilityValue("\(Int(fraction * 100)) percent")
            }
            if let next = goal.next { Text(next).font(.caption).foregroundStyle(Theme.gold) }
            if let path = goal.path { Text(path).font(.subheadline) }
        }
    }
}

/// In the Simulator, chooses which made-up runner opens the app. Never in a real build.
struct SamplePicker: View {
    var body: some View {
        #if DEBUG && targetEnvironment(simulator)
        SampleMenu()
        #endif
    }
}

#if DEBUG && targetEnvironment(simulator)
private struct SampleMenu: View {
    @Environment(AppSetup.self) private var setup
    var body: some View {
        Menu("Simulator only: \(setup.sampleData.name)") {
            ForEach([SampleData.firstDay, .casualRunner, .experiencedRunner]) { sample in
                Button(sample.name) { setup.use(sample) }
            }
        }
        .font(.subheadline).frame(maxWidth: .infinity, minHeight: 44)
    }
}
#endif
