import Foundation
import Observation

/// The first-open screen that shows what the runner has already done.
@MainActor @Observable
public final class StartingPointViewModel {
    public struct Fact: Identifiable, Equatable, Sendable {
        public var id: String { name }
        public var name: String
        public var value: String
        public var note: String
    }

    public let start: StartingPoint
    private let app: AppModel
    public init(start: StartingPoint, app: AppModel) {
        self.start = start
        self.app = app
    }

    private var state: RunnerState { app.state }
    /// The state as it will be, so the screen can show the real first run and goal progress.
    private var preview: RunnerState {
        var copy = state
        copy.begin(at: start, choice: .suggested, today: app.today)
        return copy
    }

    public var title: String {
        if start.isNewRunner { return "Day one starts here" }
        if let days = start.daysSinceRun, days >= state.engine.settings.stepBackAfterDaysOff { return "Welcome back to running" }
        return switch start.stage {
        case .runWalk: "You've already started"
        case .steady: "You're a steady runner"
        case .build: "You've built a real base"
        }
    }

    public var explanation: String {
        if start.isNewRunner {
            guard app.usesHealth else {
                return "You'll start with short runs and walks. If you've run before, you can skip ahead."
            }
            return "No past runs were found in Apple Health, so you'll start with short runs and walks. If you've run before, you can skip ahead."
        }
        let runs = "\(start.runsThisYear) \(start.runsThisYear == 1 ? "run" : "runs")"
        if start.bestNonstop == 0 {
            return "Your Watch recorded \(runs) in the past year, but not how long you ran without a break. You'll start gently, or you can skip ahead."
        }
        if start.recentRuns == 0 {
            return "You did \(runs) in the past year. After a few weeks off, starting easier lets your legs catch up."
        }
        return switch start.stage {
        case .runWalk: "You've run \(Wording.minutes(start.recentNonstop)) without stopping lately, so you can skip the earlier sessions."
        case .steady: "You've run 30 minutes or more without stopping lately, so you can skip the run and walk plan."
        case .build: "You run often and for 30 minutes or more, so one run a week can work toward your goal."
        }
    }

    public var facts: [Fact] {
        var facts: [Fact] = []
        let history = state.history, today = app.today
        if start.runsThisYear > 0 { facts.append(Fact(name: "Runs", value: "\(start.runsThisYear)", note: "In the past year")) }
        if start.bestNonstop > 0 { facts.append(Fact(name: "Longest without stopping", value: "\(Int(start.bestNonstop)) min", note: "Your best in a year")) }
        let nights = (0..<28).compactMap { history.sleepHours[today.adding(-$0)] }
        if nights.count >= 7, let usual = Statistics.median(nights) { facts.append(Fact(name: "Sleep", value: Wording.hours(usual), note: "A usual night")) }
        if let usual = state.engine.recovery.usualRestingHeartRate(history, today: today) {
            facts.append(Fact(name: "Resting heart rate", value: "\(Int(usual.rounded()))", note: "Your usual"))
        }
        if let latest = history.vo2Max.max(by: { $0.day < $1.day }) {
            facts.append(Fact(name: "Fitness score", value: "\(Int(latest.value.rounded()))", note: "VO2 max estimate"))
        }
        return facts
    }

    /// True when the app can judge recovery from the first morning.
    public var knowsRecovery: Bool { state.engine.recovery.usualRestingHeartRate(state.history, today: app.today) != nil }

    public var postcards: [Postcard] { start.postcards.compactMap { PostcardCatalog.postcard(id: $0.id) } }
    public var stage: Stage { start.stage }
    public var goalName: String { state.profile.goal?.name ?? "" }
    public var goal: GoalProgress { GoalProgress(preview, today: app.today) }

    /// Nil when a doctor should come first.
    public var nextRun: String? {
        guard !state.log.needsDoctor else { return nil }
        let state = preview
        let run = state.engine.planner.next(state.profile, log: state.log, history: state.history, today: app.today)
        return Wording.title(.run(run))
    }

    public var canStartEasier: Bool { start.stage > .runWalk || start.planPosition > 0 }
    public var canSkipAhead: Bool { start.stage == .runWalk }

    public var hasReachedGoal: Bool { goal.fraction == 1 && [.distance, .gentle].contains(state.profile.goal?.group) && state.profile.goal != .feelBetter }
    public var currentGoal: Goal? { state.profile.goal }
    public func choose(_ goal: Goal) { app.choose(goal) }

    public func begin(_ choice: StartingPoint.Choice) { app.begin(at: start, choice: choice) }
}
