import Foundation

/// How far along the runner is, in words and as a bar where a bar is honest.
public struct GoalProgress: Equatable, Sendable {
    public var line: String
    /// What comes next, such as "Next: 8 km".
    public var next: String?
    /// From 0 to 1. Nil when there is nothing fair to measure yet.
    public var fraction: Double?

    /// Why the runner may be on a shorter plan than the race they picked.
    public var path: String?

    public init(_ state: RunnerState, today: Day) {
        let record = state.record
        switch state.profile.goal {
        case .firstFiveK:
            let longest = record.longestNonstop()
            if record.hasRunFiveK {
                (line, next, fraction) = ("You've run 5 km without stopping", "Pick a new goal when you're ready", 1)
            } else if record.farthestNonstop > 0 {
                let kilometers = record.farthestNonstop
                (line, next, fraction) = ("\(Self.kilometers(kilometers)) of 5 km without stopping", nil, kilometers / 5)
            } else if longest > 0 {
                // Many new runners need about 35 minutes for 5 km.
                (line, next, fraction) = ("Longest run so far: \(Wording.minutes(longest))", "Most first 5Ks take 30 to 40 minutes", min(longest / 35, 0.95))
            } else {
                (line, fraction) = ("Your first run sets the starting point", 0)
            }
        case .tenK, .halfMarathon, .marathon:
            let coach = state.engine.planner.coach(state.profile, log: state.log, history: state.history, today: today)
            let target = state.profile.goal?.kilometers ?? 0
            let recorded = state.history.workouts.filter { $0.kind == .run }.compactMap(\.kilometers).max() ?? 0
            if coach.hasFinishedGoal || recorded >= target - 0.2 {
                (line, next, fraction) = ("You've covered \(Self.kilometers(target))", "Pick a new goal when you're ready", 1)
            } else {
                path = Self.path(state.profile, coach: coach)
                if let plan = coach.activePlan, !coach.isFinished {
                    let isStep = plan.goal != state.profile.goal
                    line = "Week \(state.profile.raceWeek + 1) of \(plan.weeks.count)" + (isStep ? " in the \(plan.goal.shortName) plan" : "")
                    if !coach.isReady(for: plan), plan.weeks[state.profile.raceWeek].kind == .race {
                        next = "Your longest run is short for this race. Choose a shorter race or a later date."
                    }
                } else {
                    line = "Building the base for your plan"
                }
                if recorded > 0 {
                    fraction = min(recorded / target, 0.99)
                    next = next ?? "Longest run: \(Self.kilometers(recorded)) of \(Self.kilometers(target))"
                }
            }
        case .comfortable:
            let sessions = RunPlanner.runWalkPlan.count
            if state.profile.stage == .runWalk {
                (line, fraction) = ("\(state.profile.planPosition) of \(sessions) sessions done", Double(state.profile.planPosition) / Double(sessions))
                next = "By the end you can run 30 minutes without stopping"
            } else {
                (line, next, fraction) = ("You can run 30 minutes without stopping", "Keep going, or pick a new goal", 1)
            }
        case .getFitter:
            let trend = FitnessTrend(readings: state.history.vo2Max, today: today, settings: state.engine.settings)
            line = trend == .noReadings ? "VO2 max: a few more outdoor runs needed" : "VO2 max: \(trend.headline)"
            let coach = state.engine.planner.fitness(DayContext(today: today, profile: state.profile, log: state.log, history: state.history))
            if coach.isActive {
                let week = coach.currentWeek
                next = week < VO2MaxPlan.weeks.count ? "Week \(week + 1) of \(VO2MaxPlan.weeks.count)" : "12 weeks done. Now keeping it up"
                fraction = min(Double(week) / Double(VO2MaxPlan.weeks.count), 1)
            } else if case .improving(_, let gain) = trend { next = "Up about \(Int(gain.rounded())) points since you started" }
        case .runFarther:
            let farthest = state.history.workouts.filter { $0.kind == .run }.compactMap(\.kilometers).max() ?? 0
            guard farthest > 0 else { (line, fraction) = ("Your first outdoor run sets the starting point", 0); return }
            line = "Longest distance: \(Self.kilometers(farthest))"
            if let target = [2.0, 3, 5, 8, 10, 15, 21.1, 30, 42.2].first(where: { $0 > farthest }) {
                (next, fraction) = ("Next: \(Self.kilometers(target))", farthest / target)
            }
        case .feelBetter:
            let minutes = (0..<7).compactMap { state.history.activeMinutes[today.adding(-$0)] }.reduce(0, +)
            (line, fraction) = ("Active in the past 7 days: \(Int(minutes)) of 150 minutes", min(minutes / 150, 1))
        case nil:
            line = ""
        }
    }

    private static func path(_ profile: RunnerProfile, coach: RaceCoach) -> String? {
        guard let goal = profile.goal else { return nil }
        let plans = RaceCoach.path(to: goal).map(\.goal)
        let current = plans.firstIndex { $0 == profile.racePlan }
        let ahead = plans.dropFirst(current.map { $0 + 1 } ?? 0).map(\.shortName)
        guard !ahead.isEmpty else { return nil }
        let now = if let current { coach.isFinished ? "recovery and base building" : "the \(plans[current].shortName) plan" } else { "building your base" }
        return "Your path to the \(goal.shortName): \(now) now, then the \(ahead.joined(separator: " plan, then the ")) plan. Each step gets your legs ready for the next."
    }

    static func kilometers(_ value: Double) -> String {
        // Rounds down, so nearly 5 km never reads as 5 km.
        let tenths = (value * 10 + 0.0001).rounded(.down) / 10
        return tenths == tenths.rounded() ? "\(Int(tenths)) km" : String(format: "%.1f km", tenths)
    }
}
