import Foundation

/// A first plan for one race distance, week by week.
/// The rules document linked in the README gives the source of each plan and marks the guesses.
public struct RacePlan: Equatable, Sendable {
    public struct Week: Equatable, Sendable {
        public enum Kind: String, Sendable { case build, easier, taper, race }
        public var kind: Kind
        public var long: Double
        public var easy: [Double]
        init(_ kind: Kind, _ long: Double, _ easy: Double...) {
            self.kind = kind
            self.long = long
            self.easy = easy
        }
    }

    public var goal: Goal
    /// A run this long in the past 30 days comes first.
    public var base: Double
    /// Below this, a shorter race or a later date is the safer choice.
    public var readyAt: Double
    public var weeks: [Week]

    public var longestTraining: Double { weeks.filter { $0.kind != .race }.map(\.long).max() ?? 0 }
    public var runsPerWeek: Int { weeks[0].easy.count + 1 }

    /// The plan with one fewer easy run each week, and an easier week after every two building weeks.
    func withMoreRecovery() -> RacePlan {
        var plan = self, built: [Week] = [], sinceEasier = 0
        for var week in weeks where week.kind != .easier {
            week.easy.removeLast()
            if week.kind == .build, sinceEasier == 2, let last = built.last {
                var easier = last
                easier.kind = .easier
                easier.long = (last.long * 0.7 * 2).rounded() / 2
                easier.easy = last.easy.map { ($0 * 0.8 * 2).rounded() / 2 }
                built.append(easier)
                sinceEasier = 0
            }
            built.append(week)
            if week.kind == .build { sinceEasier += 1 }
        }
        plan.weeks = built
        return plan
    }

    public static func plan(for goal: Goal?, moreRecovery: Bool = false) -> RacePlan? {
        guard let plan = all.first(where: { $0.goal == goal }) else { return nil }
        return moreRecovery ? plan.withMoreRecovery() : plan
    }

    /// From shortest to longest. Someone without the base for one does the plan before it.
    public static let all: [RacePlan] = [
        RacePlan(goal: .tenK, base: 5, readyAt: 7.5, weeks: [
            Week(.build, 5.5, 4, 4), Week(.build, 6, 4, 4), Week(.build, 6.5, 4, 4), Week(.easier, 4.5, 4, 4),
            Week(.build, 7, 4, 4.5), Week(.build, 7.5, 4.5, 5), Week(.build, 8, 5, 5), Week(.easier, 5.5, 4, 4),
            Week(.build, 8.5, 5, 5.5), Week(.build, 9, 5, 6), Week(.taper, 6, 4, 4), Week(.race, 10, 3, 3),
        ]),
        RacePlan(goal: .halfMarathon, base: 10, readyAt: 16, weeks: [
            Week(.build, 11, 5, 5.5), Week(.build, 12, 5.5, 6), Week(.build, 13, 6, 6.5), Week(.easier, 9, 5, 5),
            Week(.build, 14, 6, 7), Week(.build, 15, 6, 7.5), Week(.build, 16.5, 6, 8), Week(.easier, 11.5, 5, 6),
            Week(.build, 18, 6, 8), Week(.build, 19, 6, 8), Week(.taper, 12.5, 5, 6), Week(.race, 21.1, 3, 4),
        ]),
        RacePlan(goal: .marathon, base: 16, readyAt: 25, weeks: [
            Week(.build, 17.5, 6, 7, 5), Week(.build, 19, 6.5, 7.5, 5.5), Week(.easier, 13.5, 6, 6, 5),
            Week(.build, 20.5, 7, 8, 6), Week(.build, 22, 7.5, 8.5, 6.5), Week(.easier, 15, 6, 6, 5),
            Week(.build, 23.5, 8, 9, 7), Week(.build, 25, 8, 9.5, 7), Week(.easier, 17.5, 6.5, 7, 5.5),
            Week(.build, 26.5, 8, 10, 7.5), Week(.build, 28, 8, 10, 8), Week(.easier, 19.5, 7, 8, 6),
            Week(.build, 29, 8, 10, 8), Week(.taper, 20.5, 7, 8, 6), Week(.taper, 13, 6, 6, 5), Week(.race, 42.2, 5, 5),
        ]),
    ]
}

/// Fits a race plan to one runner, using only what they have actually run.
public struct RaceCoach: Sendable {
    public var profile: RunnerProfile
    public var log: TrainingLog
    public var history: HealthHistory
    public var today: Day
    public var settings: GuidanceSettings

    var moreRecovery: Bool { log.moreRecovery == true }

    /// Each day's longest run in kilometers, walking included.
    /// A run without a recorded distance is estimated from its minutes.
    func distances(days: Int) -> [Day: Double] {
        let range = today.adding(-days)...today.adding(-1)
        var result: [Day: Double] = [:]
        for run in history.workouts where run.kind == .run && range.contains(run.day) {
            result[run.day] = max(result[run.day] ?? 0, run.kilometers ?? run.minutes / settings.defaultPace)
        }
        for done in log.results where range.contains(done.day) && result[done.day] == nil && done.finishedEveryPart {
            result[done.day] = done.kilometers ?? Double(done.run.totalMinutes) / settings.defaultPace
        }
        return result
    }

    public func longest(days: Int = 30) -> Double { distances(days: days).values.max() ?? 0 }

    /// Minutes per kilometer on this runner's usual runs. Age and sex would only be a guess at this.
    public var pace: Double {
        let recent = history.workouts(.run, from: today.adding(-settings.steadyDays), through: today.adding(-1))
            .compactMap { run in run.kilometers.flatMap { $0 >= 2 ? run.minutes / $0 : nil } }
        return min(max(Statistics.median(recent) ?? settings.defaultPace, 4), 14)
    }

    public struct Need: Identifiable, Equatable, Sendable {
        public var id: String { text }
        public var text: String
        public var isMet: Bool
    }

    /// What has to be true before a plan starts.
    public func needs(for plan: RacePlan) -> [Need] {
        let month = distances(days: 28)
        var needs = [
            Need(text: "Run 30 minutes without stopping", isMet: profile.stage > .runWalk),
            Need(text: "Run at least twice a week for four weeks", isMet: month.count >= settings.regularRunsNeeded),
            Need(text: "Run \(GoalProgress.kilometers(plan.base)) in the past 30 days", isMet: longest() >= plan.base - 0.05),
        ]
        if plan.goal == .marathon {
            let base = settings.marathonBaseKilometers * (moreRecovery ? 0.75 : 1)
            needs.append(Need(text: "Run \(Int(base)) km in total over four weeks", isMet: month.values.reduce(0, +) >= base))
            // Four runs a week need days in a row, which only suit a runner with a base.
            needs.append(Need(text: "Reach the Build stage", isMet: profile.stage == .build))
        }
        return needs
    }

    func canStart(_ plan: RacePlan) -> Bool { needs(for: plan).allSatisfy(\.isMet) }

    /// The plans that lead to a goal, shortest first.
    static func path(to goal: Goal?) -> [RacePlan] {
        guard let index = RacePlan.all.firstIndex(where: { $0.goal == goal }) else { return [] }
        return Array(RacePlan.all[...index])
    }

    public var activePlan: RacePlan? { RacePlan.plan(for: profile.racePlan, moreRecovery: moreRecovery) }
    public var isFinished: Bool { activePlan.map { profile.raceWeek >= $0.weeks.count } ?? false }
    public var hasFinishedGoal: Bool { isFinished && profile.racePlan == profile.goal }

    /// Starts, changes or drops a race plan when the goal or the runner's base changes.
    func updatedProfile() -> RunnerProfile {
        var profile = profile
        let path = Self.path(to: profile.goal)
        if let current = profile.racePlan, !path.contains(where: { $0.goal == current }) {
            (profile.racePlan, profile.raceWeek, profile.raceWeekStarted) = (nil, 0, nil)
        }
        var open = path
        if let current = profile.racePlan {
            guard isFinished, current != profile.goal, let ended = profile.raceWeekStarted, today - ended >= settings.daysAfterRace else { return profile }
            open = Array(path.drop { $0.goal != current }.dropFirst())
        }
        if let next = open.last(where: canStart) {
            (profile.racePlan, profile.raceWeek, profile.raceWeekStarted) = (next.goal, 0, today)
        }
        return profile
    }

    /// The cap on any training run: 10 percent over the longest in the past 30 days.
    var limit: Double { longest() * settings.longestRunIncrease + 0.0001 }

    /// Today's run from the plan, or nil when there is no plan to follow.
    func next() -> PlannedRun? {
        guard let plan = activePlan, !isFinished, let started = profile.raceWeekStarted else { return nil }
        let week = plan.weeks[profile.raceWeek]
        let hold = week.kind == .race ? holdingKilometers : nil
        if week.kind == .race, hold == nil, !isReady(for: plan) { return nil }
        let done = DayContext(today: today, profile: profile, log: log, history: history).runDays.filter { $0 >= started && $0 < today }.count
        // A week that is running late goes straight to its long run. Missed runs are never added together.
        if done < week.easy.count, today - started < 7 {
            return run(week.easy[done], name: "Easy run", style: .easy, step: RaceStep(plan: plan.goal, week: profile.raceWeek, kilometers: 0, isLong: false, isFull: true, isRace: false))
        }
        if let hold {
            var run = run(hold, name: "Long run", style: .longer,
                          step: RaceStep(plan: plan.goal, week: profile.raceWeek, kilometers: 0, isLong: true, isFull: false, isRace: false, isHold: true))
            run.race?.isFull = false
            return run
        }
        let isRace = week.kind == .race
        return run(week.long, name: isRace ? "Race day" : "Long run", style: .longer,
                   step: RaceStep(plan: plan.goal, week: profile.raceWeek, kilometers: 0, isLong: true, isFull: true, isRace: isRace))
    }

    private func run(_ planned: Double, name: String, style: PlannedRun.Style, step: RaceStep) -> PlannedRun {
        let pace = pace
        // Race day is longer than any training run, which is how marathon plans work. The app says so.
        let wanted = step.isRace ? planned : min(planned, settings.longestTrainingMinutes / pace)
        let kilometers = step.isRace ? planned : min(wanted, limit)
        // The distance covers the walks at each end too, so take them off the running part.
        let (running, cooldown) = CoolDown.split(total: (kilometers * pace).rounded(.down), style: style)
        var run = PlannedRun(name: name, style: style, blocks: [Block([Segment(.run, running)])], cooldown: cooldown)
        run.race = step
        run.race?.kilometers = kilometers
        run.race?.isFull = kilometers >= wanted * 0.9
        return run
    }

    public func isReady(for plan: RacePlan) -> Bool { longest(days: 45) >= plan.readyAt }

    /// Days since a marathon, from the plan or from the Watch.
    var daysSinceMarathon: Int? {
        let ran = history.workouts.filter { $0.kind == .run && ($0.kilometers ?? 0) >= 42 }.map(\.day)
            + log.results.filter { $0.finishedEveryPart && $0.run.race?.isRace == true && $0.run.race?.plan == .marathon }.map(\.day)
        return ran.filter { $0 < today }.max().map { today - $0 }
    }
}
