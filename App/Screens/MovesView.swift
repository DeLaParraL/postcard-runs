import RunnerKit
import SwiftUI
import UIKit

/// The stretches before a run: what they are, then one at a time with a timer.
struct StretchView: View {
    let app: AppModel
    var body: some View {
        MovesView(title: "Stretch before you run", session: .stretches,
                  intro: "Optional, and about \(MoveSession.stretches.minutes) minutes. Walk for a few minutes first if you can. Many runners feel more ready after this, though it hasn't been shown to prevent injuries.",
                  note: "Move smoothly and stay in a range that feels good. Stop if anything hurts.",
                  finish: "I'm ready to run", lesson: "stretching", app: app) { app.finishStretching() }
    }
}

/// Today's strength routine.
struct StrengthView: View {
    let app: AppModel
    var body: some View {
        let routine = app.strengthRoutine
        MovesView(title: routine.name, session: MoveSession(routine),
                  intro: "\(MoveSession(routine).minutes) minutes: four moves, three times around. \(routine.needs)",
                  note: "Stop each set while you could still do one or two more. If you have pain, a recent injury or a condition such as weak bones, ask a doctor or physical therapist first. Stop if anything hurts.",
                  finish: "Collect my stamp", lesson: "strength", app: app) { app.finishStrength() }
    }
}

private struct MovesView: View {
    let title: String
    @State var session: MoveSession
    let intro: String
    let note: String
    let finish: String
    let lesson: String
    let app: AppModel
    let done: () -> Void
    @State private var hasStarted = false
    @State private var usesEasier: Set<String> = []
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if session.isFinished { finished } else if hasStarted { player } else { overview }
            }
            .padding(20)
        }
        .interactiveDismissDisabled(hasStarted && !session.isFinished)
        .task(id: hasStarted) {
            guard hasStarted else { return }
            while !Task.isCancelled, !session.isFinished {
                try? await Task.sleep(for: .seconds(1))
                if !Task.isCancelled { session.tick() }
            }
        }
        // The phone lies on the floor during a move, so the screen stays on.
        .onChange(of: hasStarted && !session.isFinished) { UIApplication.shared.isIdleTimerDisabled = $1 }
        .onChange(of: scenePhase) { if scenePhase != .active { session.isPaused = true } }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .sensoryFeedback(.impact(weight: .heavy), trigger: session.isResting)
        .sensoryFeedback(.success, trigger: session.isFinished)
        #if DEBUG
        // "-move 4" opens the fourth move and "-easier YES" its easier version, for screenshots.
        .onAppear {
            let move = UserDefaults.standard.integer(forKey: "move")
            guard move > 0, !hasStarted else { return }
            while session.index < move - 1 || session.isResting { session.advance() }
            if UserDefaults.standard.bool(forKey: "easier") { usesEasier = Set(session.moves.map(\.id)) }
            hasStarted = true
        }
        #endif
    }

    @ViewBuilder private var overview: some View {
        Headline(title, size: 46).padding(.top, 12)
        Text(intro).foregroundStyle(Theme.textSoft)
        Button("Start") { hasStarted = true }.buttonStyle(.main)
        Panel(spacing: 12) {
            ForEach(session.moves) { move in
                HStack(spacing: 14) {
                    MoveFigure(poses: move.usual.poses, isSmall: true).frame(width: 84)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(move.name).font(.headline)
                        Text(move.amount).font(.subheadline).foregroundStyle(Theme.textSoft)
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
                if move.id != session.moves.last?.id { Divider() }
            }
        }
        Text(note).font(.subheadline).foregroundStyle(Theme.textSoft)
        Button("What the research says") { app.sheet = .lesson(id: lesson) }.buttonStyle(.pill)
        Button("Not now") { app.sheet = nil }.buttonStyle(.second)
    }

    @ViewBuilder private var player: some View {
        let move = session.move, isEasier = usesEasier.contains(move.id)
        let version = isEasier ? move.easier ?? move.usual : move.usual
        HStack {
            Text(session.rounds > 1 ? "Round \(session.round) of \(session.rounds), move \(session.number) of \(session.moves.count)" : "Move \(session.number) of \(session.moves.count)")
                .font(.subheadline.bold()).foregroundStyle(Theme.gold)
            Spacer()
            Button("Close", systemImage: "xmark") { app.sheet = nil }.labelStyle(.iconOnly).buttonStyle(.pill)
        }
        .padding(.top, 8)
        VStack(alignment: .leading, spacing: 2) {
            if session.isResting { Text("Rest. Next up").font(.headline).foregroundStyle(Theme.teal) }
            Headline(move.name, size: 42)
            Text(move.amount).font(.headline).foregroundStyle(Theme.textSoft)
        }
        Panel { MoveFigure(poses: version.poses).frame(maxWidth: .infinity).frame(maxHeight: 220) }
        HStack(spacing: 16) {
            Text("\(session.secondsLeft)").font(.headline(58)).monospacedDigit().contentTransition(.numericText())
                .foregroundStyle(session.isResting ? Theme.teal : Theme.text).frame(minWidth: 76, alignment: .leading)
                .accessibilityLabel("\(session.secondsLeft) seconds left")
            ProgressView(value: min(max(session.fraction, 0), 1)).tint(session.isResting ? Theme.teal : Theme.pink)
            Button(session.isPaused ? "Go on" : "Pause", systemImage: session.isPaused ? "play.fill" : "pause.fill") { session.isPaused.toggle() }
                .labelStyle(.iconOnly).buttonStyle(.pill)
        }
        if move.easier != nil {
            Picker("Version", selection: Binding(get: { isEasier }, set: { if $0 { usesEasier.insert(move.id) } else { usesEasier.remove(move.id) } })) {
                Text("Usual").tag(false)
                Text("Easier").tag(true)
            }
            .pickerStyle(.segmented)
        }
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(version.steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(index + 1)").font(.headline).foregroundStyle(Theme.gold)
                    Text(step)
                }
                .accessibilityElement(children: .combine)
            }
        }
        PillPair {
            Button("Back") { session.back() }
            Button(session.isResting ? "Skip the rest" : "Next") { session.advance() }
        }
        if session.rounds > 1, session.canFinishEarly { Button("That's enough for today", action: done).buttonStyle(.second) }
    }

    @ViewBuilder private var finished: some View {
        Headline("Nice work", size: 52).padding(.top, 12)
        Text(session.rounds > 1 ? "You did every round. Your muscles get stronger while you rest, so leave a day or two before the next one."
                                : "You're loose and warm. Start with your warm-up walk, and the Watch will leave its own moves out today.").foregroundStyle(Theme.textSoft)
        Button(finish, action: done).buttonStyle(.main)
    }
}
