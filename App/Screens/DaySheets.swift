import RunnerKit
import SwiftUI

struct CheckInView: View {
    let app: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Headline("How do you feel?", size: 46).padding(.top, 12)
                ForEach(CheckIn.everyday, id: \.self, content: button)
                Text("Something isn't right").font(.headline).padding(.top, 12)
                ForEach(CheckIn.problems, id: \.self, content: button)
            }
            .padding(20)
        }
    }

    private func button(_ answer: CheckIn) -> some View {
        ChoiceButton(title: answer.name) { Task { await app.answer(answer) } }
    }
}

struct PlanSentView: View {
    let app: AppModel
    let run: PlannedRun
    @Environment(AppSetup.self) private var setup

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Headline("It's on your Watch", size: 46).padding(.top, 12)
                Text("Open the Workout app on your Watch and tap this plan\(run.isRealRace ? " as you cross the start line" : ""). \(run.isRealRace && !run.hasWalkBreaks ? "It tells you when each part of your pacing plan begins." : run.segments.contains { $0.kind == .quick } ? "It buzzes when it's time to speed up or ease off." : run.hasWalkBreaks ? "It buzzes when it's time to run or walk." : "It keeps time for you.")")
                // The pacing plan for a race is only in Apple's Workout app.
                if app.usesHealth, !run.isRealRace {
                    Text("Want to see your heart rate zone as a color, and feel a tap when you're going too fast? Open this app on your Watch instead and tap Start run.").foregroundStyle(Theme.textSoft)
                }
                Panel(spacing: 10) {
                    Text(run.name).font(.headline(30, relativeTo: .title2))
                    PlanStrip(segments: run.segments, steps: run.stepsWithWalks)
                }
                if case .new(let variety) = run.change {
                    Panel(spacing: 6) {
                        Label(variety.name, systemImage: variety.symbol).font(.subheadline.bold()).foregroundStyle(Theme.gold)
                        Text(variety.summary).foregroundStyle(Theme.textSoft)
                    }
                }
                if let why = CoolDown.why(run) {
                    Panel(spacing: 6) {
                        Label(run.isRealRace ? "After you finish" : "Cool down", systemImage: "figure.walk").font(.subheadline.bold()).foregroundStyle(Theme.teal)
                        Text(why).foregroundStyle(Theme.textSoft)
                    }
                }
                if app.state.log.onTreadmill(run) {
                    Panel(spacing: 6) {
                        Label("On the treadmill", systemImage: "figure.run.treadmill").font(.subheadline.bold()).foregroundStyle(Theme.teal)
                        Text("Your Watch can't change the treadmill's speed, so change it yourself at each buzz. Clip on the safety key, and wait for the belt to stop before you step off.").foregroundStyle(Theme.textSoft)
                    }
                }
                if run.totalMinutes > 60 {
                    Label("Bring a drink and some carbs, and start on them early.", systemImage: "fork.knife").font(.subheadline.weight(.semibold))
                }
                let zones = HeartZonesViewModel(app: app, run: run)
                if let feel = zones.feel {
                    Panel(spacing: 8) {
                        Label("How it should feel", systemImage: "heart.fill").font(.subheadline.bold()).foregroundStyle(Theme.pink)
                        Text(feel.title).font(.headline)
                        Text(feel.talk).foregroundStyle(Theme.textSoft)
                        if let range = zones.range { Text(range).font(.subheadline.bold()) }
                    }
                }
                Text("If you feel chest pain, dizziness or unusual breathlessness, stop and call emergency services.")
                    .font(.subheadline).foregroundStyle(Theme.textSoft)
                Button("Got it") { app.sheet = nil }.buttonStyle(.main)
                #if DEBUG
                if let sample = setup.sample {
                    Button("Debug: pretend I finished this run") {
                        sample.recordRun(minutes: run.totalMinutes)
                        app.sheet = nil
                        Task {
                            // Let this sheet close before the next one opens.
                            try? await Task.sleep(for: .milliseconds(600))
                            await app.refresh()
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                }
                #endif
            }
            .padding(20)
        }
    }
}

struct RunFeedbackView: View {
    let app: AppModel
    @State private var finishedEveryPart = true
    @State private var feeling = RunFeeling.good
    private var isRace: Bool { app.state.isRaceDay(app.feedbackDay) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Headline(isRace ? "How was the race?" : app.feedbackDay == app.today ? "You ran today" : "You ran on \(app.feedbackDay.weekday)", size: 46).padding(.top, 12)
                Panel(spacing: 14) {
                    Text("How did it feel?").font(.headline)
                    Picker("How did it feel?", selection: $feeling) {
                        ForEach(RunFeeling.allCases, id: \.self) { Text($0.name).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    if app.hadPlan { Toggle(isRace ? "I crossed the finish line" : "I finished every part of the plan", isOn: $finishedEveryPart) }
                }
                Text(!app.hadPlan ? "This run wasn't part of your plan, so your plan keeps its place." : isRace ? "Walking counts. Stopping early can be the right call too, and today still earns a stamp if a run was planned." : app.state.log.changes?[app.feedbackDay] == nil ? "Stopping early is fine. You'll get another go at the same run." : "You changed this run, so go by what you chose. It earns a full stamp.").font(.subheadline).foregroundStyle(Theme.textSoft)
                Button(isRace ? "Save my race" : "Save my run") { app.finishRun(finishedEveryPart: finishedEveryPart, feeling: feeling) }.buttonStyle(.main)
                if isRace { Button("Not finished yet") { app.sheet = nil }.buttonStyle(.second) }
            }
            .padding(20)
        }
        .interactiveDismissDisabled()
    }
}

struct RewardView: View {
    let app: AppModel
    let reward: Reward
    @State private var hasLanded = false
    @State private var isMarked = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                Spacer(minLength: 60)
                picture
                Headline(title, size: isRest ? 48 : 58)
                Text(message).foregroundStyle(Theme.textSoft)
                if let filled { StampRow(stamps: app.state.profile.newestStamps(filled), width: 60) }
                Button("Continue") { app.dismissReward() }.buttonStyle(.main).padding(.top, 12)
            }
            .multilineTextAlignment(.center)
            .padding(24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background {
            // Earning something is the only time the app glows.
            RadialGradient(colors: [Theme.hex(0xff7a4d), Theme.hex(0xb5287f), Theme.plum], center: UnitPoint(x: 0.5, y: 0.27), startRadius: 0, endRadius: 430)
                .opacity(hasLanded ? 1 : 0).background(Theme.background).ignoresSafeArea()
        }
        .task {
            // The stamp drops onto the card, then the postmark is pressed over it.
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .easeIn(duration: 0.22)) { hasLanded = true }
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 100 : 520))
            withAnimation(.easeIn(duration: 0.12)) { isMarked = true }
        }
        .sensoryFeedback(.impact(weight: .heavy), trigger: hasLanded)
        .sensoryFeedback(.impact(weight: .medium), trigger: isMarked)
        .accessibilityAddTraits(.isModal)
    }

    @ViewBuilder private var picture: some View {
        switch reward {
        case .stamp, .goldEdge:
            let stamp = app.state.profile.stamps.last { stamp in
                // A late report can add a stamp behind a newer one.
                if case .stamp(_, let source) = reward { stamp.source == source } else { true }
            } ?? Stamp(day: app.today, source: .run)
            VStack(spacing: 14) {
                Color.clear.frame(width: 268, height: 232)
                    .onPaper(corner: 3)
                    .shadow(color: .black.opacity(0.35), radius: 14, y: 10)
                    .overlay {
                        StampFace(stamp: stamp).frame(width: 156)
                            .shadow(color: .black.opacity(0.3), radius: hasLanded ? 2 : 24, y: hasLanded ? 1 : 26)
                            .rotationEffect(.degrees(3))
                            .modifier(Landing(hasLanded: hasLanded || reduceMotion))
                            .offset(x: 38)
                    }
                    .overlay(alignment: .bottomLeading) {
                        Postmark(day: stamp.day, hasWaves: true).scaleEffect(isMarked ? 1.5 : 2, anchor: .leading).opacity(isMarked ? 1 : 0).offset(x: 10, y: -44)
                    }
                    .rotationEffect(.degrees(-4))
                Text(stamp.picture.name).font(.headline(26, relativeTo: .title2)).foregroundStyle(Theme.paper)
            }
        case .postcard(let card):
            VStack(alignment: .leading, spacing: 10) {
                PostcardImage(card: card, height: 210)
                Text(card.name).font(.headline(32, relativeTo: .title)).padding(.horizontal, 4)
            }
            .padding(10).onPaper(corner: 3)
            .rotationEffect(.degrees(-4)).shadow(color: .black.opacity(0.35), radius: 14, y: 10).padding(.horizontal, 12)
            .modifier(Landing(hasLanded: hasLanded || reduceMotion))
        case .newStage:
            PostcardImage(art: "today-sunrise-run", description: "", height: 210).postcardEdge(10)
                .rotationEffect(.degrees(-3)).padding(.horizontal, 12).accessibilityHidden(true)
                .modifier(Landing(hasLanded: hasLanded || reduceMotion))
        }
    }

    /// Falls from above the page and stops dead, the way a rubber stamp does.
    private struct Landing: ViewModifier {
        let hasLanded: Bool
        func body(content: Content) -> some View { content.scaleEffect(hasLanded ? 1 : 2.4).opacity(hasLanded ? 1 : 0) }
    }

    private var filled: Int? {
        switch reward { case .stamp(let filled, _), .goldEdge(let filled): filled; default: nil }
    }

    private var isRest: Bool {
        switch reward { case .stamp(_, .rest), .goldEdge: true; default: false }
    }

    private var title: String {
        switch reward {
        case .stamp(_, .rest): "Thank you for listening to your body"
        case .goldEdge: "Your stamp turned gold"
        case .stamp: "Stamp earned"
        case .postcard(let card): card.isRace ? "You finished!" : "New postcard"
        case .newStage(let stage): "You've reached \(stage.name)"
        }
    }

    private var message: String {
        switch reward {
        case .stamp(_, .rest): "See you tomorrow! Your plan will wait for you."
        case .goldEdge: "You rested and learned something too."
        case .stamp(_, .run): "You did the run your body was ready for."
        case .stamp(_, .lesson): "You learned something and gave your body time to recover."
        case .stamp(_, .walk): "An easy walk keeps the habit going."
        case .stamp(_, .strength): "Stronger legs support your running."
        case .postcard(let card) where card.isRace: "\(card.name) is yours to keep, and it's now on a postcard."
        case .postcard(let card): card.how == "Earn five stamps" ? "Five days on plan. Every run, walk and rest day counted." : "\(card.how). You did it!"
        case .newStage(let stage): stage.summary
        }
    }
}
