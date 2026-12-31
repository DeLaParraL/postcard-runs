import Foundation

/// Decides what a run looks like. Whether to run at all is the guidance engine's job.
public struct RunPlanner: Sendable {
    public var settings: GuidanceSettings
    public init(settings: GuidanceSettings = .init()) { self.settings = settings }

    /// Nine weeks, three runs a week, based on the NHS Couch to 5K plan.
    public static let runWalkPlan: [PlannedRun] = {
        func session(_ blocks: [Block]) -> PlannedRun {
            let nonstop = blocks.count == 1 && blocks[0].times == 1 && blocks[0].segments.count == 1
            return PlannedRun(name: nonstop ? "Easy run" : "Run and walk", blocks: blocks)
        }
        func line(_ parts: Segment...) -> [Block] { [Block(parts)] }
        let week1 = session([Block([Segment(.run, 1), Segment(.walk, 1.5)], times: 8)])
        let week2 = session([Block([Segment(.run, 1.5), Segment(.walk, 2)], times: 6)])
        let week3 = session([Block([Segment(.run, 1.5), Segment(.walk, 1.5), Segment(.run, 3), Segment(.walk, 3)], times: 2)])
        let week4 = session(line(Segment(.run, 3), Segment(.walk, 1.5), Segment(.run, 5), Segment(.walk, 2.5),
                                 Segment(.run, 3), Segment(.walk, 1.5), Segment(.run, 5)))
        let nonstop = { (minutes: Double) in session(line(Segment(.run, minutes))) }
        return [week1, week1, week1, week2, week2, week2, week3, week3, week3, week4, week4, week4,
                session(line(Segment(.run, 5), Segment(.walk, 3), Segment(.run, 5), Segment(.walk, 3), Segment(.run, 5))),
                session(line(Segment(.run, 8), Segment(.walk, 5), Segment(.run, 8))),
                nonstop(20),
                session(line(Segment(.run, 5), Segment(.walk, 3), Segment(.run, 8), Segment(.walk, 3), Segment(.run, 5))),
                session(line(Segment(.run, 10), Segment(.walk, 3), Segment(.run, 10))),
                nonstop(25), nonstop(25), nonstop(25), nonstop(25),
                nonstop(28), nonstop(28), nonstop(28),
                nonstop(30), nonstop(30), nonstop(30)]
    }()

    static func easy(_ minutes: Double) -> PlannedRun {
        PlannedRun(name: "Easy run", blocks: [Block([Segment(.run, minutes)])])
    }

    public func coach(_ profile: RunnerProfile, log: TrainingLog, history: HealthHistory, today: Day) -> RaceCoach {
        RaceCoach(profile: profile, log: log, history: history, today: today, settings: settings)
    }

    public func fitness(_ day: DayContext) -> FitnessCoach { FitnessCoach(day: day, settings: settings) }

    public func runsPerWeek(_ profile: RunnerProfile, log: TrainingLog, history: HealthHistory, today: Day) -> Int {
        let coach = coach(profile, log: log, history: history, today: today)
        if let plan = coach.activePlan, !coach.isFinished { return plan.runsPerWeek }
        let context = DayContext(today: today, profile: profile, log: log, history: history)
        if fitness(context).isActive { return log.moreRecovery == true ? 2 : 3 }
        return settings.runsPerWeek(in: profile.stage) - (log.moreRecovery == true ? 1 : 0)
    }

    public func next(_ profile: RunnerProfile, log: TrainingLog, history: HealthHistory, today: Day) -> PlannedRun {
        let coach = coach(profile, log: log, history: history, today: today)
        if profile.stage > .runWalk, let run = coach.next() { return run }
        let fitness = fitness(DayContext(today: today, profile: profile, log: log, history: history))
        if fitness.isActive {
            return fitness.next(limit: limit(log: log, history: history, today: today), usual: easyMinutes(log: log, history: history, today: today))
        }
        switch profile.stage {
        case .runWalk:
            return Self.runWalkPlan[min(max(profile.planPosition, 0), Self.runWalkPlan.count - 1)]
        case .steady:
            return Self.easy(easyMinutes(log: log, history: history, today: today))
        case .build:
            let hadKeyRun = log.results.contains { $0.run.style.isHard && today - $0.day <= settings.weekLookbackDays }
            if !hadKeyRun, coach.activePlan == nil, let key = keyRun(profile.goal, log: log, history: history, today: today) { return key }
            return Self.easy(easyMinutes(log: log, history: history, today: today))
        }
    }

    /// A clearly gentler run, for a week the runner asked to ease off.
    public func gentler(_ profile: RunnerProfile) -> PlannedRun {
        profile.stage == .runWalk ? Self.runWalkPlan[max(0, profile.planPosition - settings.stepBackSessions)] : Self.easy(settings.easierWeekMinutes)
    }

    /// The same run as last time, or an easier one after a long break.
    public func repeating(_ profile: RunnerProfile, log: TrainingLog, history: HealthHistory, daysSinceRun: Int?, today: Day) -> PlannedRun {
        if let days = daysSinceRun, days >= settings.stepBackAfterDaysOff {
            guard profile.stage == .runWalk else { return Self.easy(25) }
            return Self.runWalkPlan[max(0, profile.planPosition - 1 - settings.stepBackSessions)]
        }
        // The hard session waits for a better day.
        if profile.goal == .getFitter, profile.stage == .build {
            return Self.easy(min(settings.planEasyMinutes, limit(log: log, history: history, today: today)))
        }
        // A repeat day exists to ease off, so it never repeats a faster or longer run.
        // The runner's own runs have no plan in them, and a shortened run isn't the one to come back to.
        if let last = log.results.last?.run, !last.style.isHard, last.longestNonstop > 0, last.change == nil, !last.isRealRace { return last }
        return profile.stage == .runWalk
            ? Self.runWalkPlan[max(0, min(profile.planPosition, Self.runWalkPlan.count) - 1)]
            : Self.easy(easyMinutes(log: log, history: history, today: today))
    }

    private func keyRun(_ goal: Goal?, log: TrainingLog, history: HealthHistory, today: Day) -> PlannedRun? {
        switch goal {
        case .firstFiveK:
            return RunningRecord(log: log, history: history).hasRunFiveK ? nil : longer(log: log, history: history, today: today)
        case .runFarther, .tenK, .halfMarathon, .marathon:
            return longer(log: log, history: history, today: today)
        // The VO2 max plan has its own runs.
        case .getFitter, .comfortable, .feelBetter, nil:
            return nil
        }
    }

    private func longer(log: TrainingLog, history: HealthHistory, today: Day) -> PlannedRun {
        let minutes = min(limit(log: log, history: history, today: today), settings.longestTrainingMinutes)
        return PlannedRun(name: "Longer run", style: .longer, blocks: [Block([Segment(.run, minutes)])])
    }

    /// No run may be more than 10% longer than the longest in the past 30 days.
    func limit(log: TrainingLog, history: HealthHistory, today: Day) -> Double {
        let longest = RunningRecord(log: log, history: history).longestNonstop(from: today.adding(-30), through: today.adding(-1))
        return ((longest > 0 ? longest : 25) * settings.longestRunIncrease + 0.0001).rounded(.down)
    }

    /// How long a plain easy run is today, whichever plan it belongs to.
    func easyLength(_ day: DayContext) -> Double {
        let limit = limit(log: day.log, history: day.history, today: day.today)
        return fitness(day).isActive ? min(max(settings.planEasyMinutes, day.log.easyTarget ?? 0), limit) : easyMinutes(log: day.log, history: day.history, today: day.today)
    }

    /// Thirty minutes, or this runner's usual length if they already run longer.
    private func easyMinutes(log: TrainingLog, history: HealthHistory, today: Day) -> Double {
        let typical = RunningRecord(log: log, history: history).typicalMinutes(today: today, days: settings.steadyDays) ?? 30
        return min(min(max(typical.rounded(.down), 30, log.easyTarget ?? 0), settings.longestEasyRun), limit(log: log, history: history, today: today))
    }
}

extension RunResult {
    /// True only for a run with no walking whose running part must have covered 5 km.
    /// The recorded distance includes the warm-up and cool-down walks, so allow for them.
    public var isNonstopFiveK: Bool {
        guard finishedEveryPart, !run.hasWalkBreaks, !run.mayIncludeWalks, let kilometers else { return false }
        let walked = (run.warmup + run.cooldown) * 0.1  // 6 km an hour, a brisk walk
        return kilometers - walked >= 5
    }
}
