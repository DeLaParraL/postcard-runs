import Foundation

/// Where a runner begins, judged from the runs their Watch already recorded.
/// VO2 max and sleep are shown to the runner but never decide the start:
/// a score can be several points off, while a run someone finished is a fact.
public struct StartingPoint: Equatable, Sendable {
    public enum Choice: Sendable { case suggested, easier, canRunThirty }

    public var stage: Stage
    public var planPosition: Int
    public var runsThisYear: Int
    public var recentRuns: Int
    public var daysSinceRun: Int?
    /// Best in the past six weeks, which is what decides the start.
    public var recentNonstop: Double
    /// Best in the past year, which is what earns postcards.
    public var bestNonstop: Double
    public var postcards: [EarnedPostcard]

    public var isNewRunner: Bool { runsThisYear == 0 }

    public init(history: HealthHistory, today: Day, settings: GuidanceSettings = .init()) {
        let runs = history.workouts.filter { $0.kind == .run && $0.day <= today }
        let windowStart = today.adding(-settings.steadyDays)
        let recent = runs.filter { $0.day >= windowStart }
        runsThisYear = runs.count
        recentRuns = recent.count
        daysSinceRun = runs.map(\.day).max().map { today - $0 }
        let longestLately = recent.compactMap { $0.stretch?.minutes }.max() ?? 0
        recentNonstop = longestLately
        bestNonstop = runs.compactMap { $0.stretch?.minutes }.max() ?? 0

        let plan = RunPlanner.runWalkPlan
        if recentNonstop >= 30 {
            stage = recentRuns >= settings.steadyRunsNeeded ? .build : .steady
            planPosition = plan.count
        } else {
            stage = .runWalk
            // The session just before the first one longer than anything they ran lately.
            let next = plan.firstIndex { $0.longestNonstop > longestLately } ?? plan.count - 1
            planPosition = recentNonstop < 1 ? 0 : max(0, next - 1)
            // A break since the last run means starting a week easier.
            if let daysSinceRun, daysSinceRun >= settings.stepBackAfterDaysOff {
                planPosition = max(0, planPosition - settings.stepBackSessions)
            }
        }

        // Each past first counts, on the day it happened.
        var cards: [EarnedPostcard] = []
        for run in runs.sorted(by: { $0.day < $1.day }) {
            for card in PostcardCatalog.milestones where !cards.contains(where: { $0.id == card.id }) {
                if PostcardCatalog.isEarned(card, minutes: run.stretch?.minutes ?? 0, ranFiveK: (run.stretch?.kilometers ?? 0) >= 5,
                                            kilometers: run.kilometers ?? 0) {
                    cards.append(EarnedPostcard(id: card.id, day: run.day))
                }
            }
        }
        postcards = cards
    }

    /// The stage and place in the plan after the runner's own choice.
    func adjusted(_ choice: Choice, settings: GuidanceSettings) -> (stage: Stage, position: Int) {
        let plan = RunPlanner.runWalkPlan
        switch choice {
        case .suggested: return (stage, planPosition)
        case .canRunThirty: return (max(stage, .steady), plan.count)
        case .easier:
            switch stage {
            case .build: return (.steady, plan.count)
            // The first session with 28 minutes, two short of a steady run.
            case .steady: return (.runWalk, plan.firstIndex { $0.longestNonstop == 28 } ?? 0)
            case .runWalk: return (.runWalk, max(0, planPosition - settings.stepBackSessions))
            }
        }
    }
}

extension RunnerState {
    /// Someone with a plan already, for example on a new iPhone, keeps it.
    public var needsStartingPoint: Bool {
        log.finishedScreening && log.choseStartingPoint != true
            && profile.stage == .runWalk && profile.planPosition == 0 && profile.stamps.isEmpty && log.results.isEmpty
    }

    public mutating func begin(at start: StartingPoint, choice: StartingPoint.Choice, today: Day) {
        (profile.stage, profile.planPosition) = start.adjusted(choice, settings: engine.settings)
        profile.stageStarted = profile.stage == .runWalk ? nil : today
        for card in start.postcards where !profile.postcards.contains(where: { $0.id == card.id }) { profile.postcards.append(card) }
        log.choseStartingPoint = true
    }

    public var record: RunningRecord { RunningRecord(log: log, history: history) }
}
