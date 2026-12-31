import Foundation

/// How a runner's training compares with the race they signed up for.
public enum RaceReadiness: Equatable, Sendable {
    /// They have run far enough lately.
    case ready
    /// There is time to get there, with this many weeks to spare.
    case onTrack(spareWeeks: Int)
    /// Training safely would take longer than there is. This many weeks are needed.
    case tooSoon(weeksNeeded: Int)
}

/// A way to spread effort over a race. It gives a range, never a target time.
public struct PacePlan: Equatable, Sendable {
    public struct Part: Identifiable, Equatable, Sendable {
        public var id: String { name }
        public var name: String
        public var from: Double
        public var to: Double
        public var advice: String
        /// Minutes per kilometer. Nil until the Watch has measured the runner's own pace.
        public var pace: ClosedRange<Double>?
    }
    public var parts: [Part]
    /// Minutes, rounded out to fives. Nil when there is no measured pace.
    public var finish: ClosedRange<Int>?

    /// How long the gentle start, the middle and the end are, in kilometers.
    public static func split(_ distance: Goal) -> [Double] {
        let total = distance.kilometers ?? 5
        let (start, end) = switch distance {
        case .marathon: (5.0, 10.0)
        case .halfMarathon: (3.0, 4.0)
        case .tenK: (2.0, 2.0)
        default: (1.0, 1.0)
        }
        return [start, total - start - end, end]
    }

    public init(distance: Goal, usualPace: Double?, settings: GuidanceSettings = .init()) {
        let lengths = Self.split(distance), isMarathon = distance == .marathon
        let slower = 1 + settings.raceStartSlower
        // Most first marathons slow down near the end, so the plan says so instead of asking for more.
        let end: (Double, Double) = isMarathon ? (1, 1 + settings.marathonSlowdown) : (1 - settings.raceFinishFaster, 1)
        let factors = [(1, slower), (1, 1), end]
        let words = [
            ("Start gently", "Everyone around you will go out fast. Let them. You should be able to talk in full sentences."),
            ("Settle in", "Keep the effort you know from training. Walk whenever you want, such as at the drink stations."),
            isMarathon ? ("Keep it steady", "It's normal to slow down here. Shorter steps and walk breaks are part of the plan.")
                       : ("Finish strong", "If you feel good, go a little faster. If not, hold on or walk. Both finish the race."),
        ]
        var at = 0.0
        parts = zip(lengths, zip(factors, words)).enumerated().map { index, item in
            let (length, (factor, word)) = item
            defer { at += length }
            // The start is only ever slower than usual, so its range begins halfway there.
            let low = index == 0 ? 1 + settings.raceStartSlower / 2 : factor.0
            return Part(name: word.0, from: at, to: at + length, advice: word.1, pace: usualPace.map { $0 * low...$0 * factor.1 })
        }
        if usualPace != nil {
            let low = parts.reduce(0) { $0 + ($1.to - $1.from) * ($1.pace?.lowerBound ?? 0) }
            let high = parts.reduce(0) { $0 + ($1.to - $1.from) * ($1.pace?.upperBound ?? 0) } * slower
            finish = Int((low / 5).rounded(.down)) * 5...Int((high / 5).rounded(.up)) * 5
        }
    }
}

extension RaceCoach {
    /// The race that hasn't happened yet, today's included.
    var comingRace: Race? { profile.race.flatMap { $0.day >= today ? $0 : nil } }

    /// Nil until the Watch has measured at least three runs of 2 km or more.
    public var measuredPace: Double? {
        let runs = history.workouts(.run, from: today.adding(-settings.steadyDays), through: today.adding(-1)).filter { ($0.kilometers ?? 0) >= 2 }
        return runs.count >= settings.runsForPacePlan ? pace : nil
    }

    func isReady(forDistance distance: Goal) -> Bool {
        let needed = RacePlan.plan(for: distance)?.readyAt ?? settings.readyForFiveK
        return longest(days: 45) >= needed - 0.05
    }

    public func readiness(for race: Race) -> RaceReadiness {
        if isReady(forDistance: race.distance) { return .ready }
        let needed = weeksNeeded(for: race.distance), available = max(0, (race.day - today) / 7)
        return available >= needed ? .onTrack(spareWeeks: available - needed) : .tooSoon(weeksNeeded: needed)
    }

    /// Weeks of training still ahead before this distance, following the same steps as the plans.
    func weeksNeeded(for distance: Goal) -> Int {
        let left = max(0, RunPlanner.runWalkPlan.count - profile.planPosition)
        let start = profile.stage == .runWalk ? (left + 2) / 3 : 0
        let path = Self.path(to: distance)
        guard !path.isEmpty else { return min(max(start, 1), settings.weeksToFirstFiveK) }
        func weeks(_ plan: RacePlan) -> Int { (RacePlan.plan(for: plan.goal, moreRecovery: moreRecovery) ?? plan).weeks.count }
        if let index = path.firstIndex(where: { $0.goal == profile.racePlan }) {
            // One week between plans to recover.
            return max(0, weeks(path[index]) - profile.raceWeek) + path[(index + 1)...].reduce(0) { $0 + weeks($1) + 1 }
        }
        if let index = path.lastIndex(where: canStart) { return path[index...].reduce(-1) { $0 + weeks($1) + 1 } }
        return start + settings.weeksToBuildBase + path.reduce(-1) { $0 + weeks($1) + 1 }
    }

    /// The race itself, as today's run. It has no warm-up step, because the clock starts at the line.
    func raceRun(_ race: Race) -> PlannedRun {
        let minutes = (race.kilometers * pace).rounded()
        var blocks = [Block([Segment(.run, minutes)])]
        // Someone who still trains with walk breaks races with them too.
        if profile.stage == .runWalk {
            let session = RunPlanner.runWalkPlan[min(profile.planPosition, RunPlanner.runWalkPlan.count - 1)]
            if session.hasWalkBreaks {
                let run = session.segments.filter { $0.kind == .run }.map(\.minutes).max() ?? 1, walk = 2.0
                blocks = [Block([Segment(.run, run), Segment(.walk, walk)], times: max(1, Int((minutes / (run + walk)).rounded(.up))))]
            }
        }
        var planned = PlannedRun(name: "Race day", style: .longer, warmup: 0, blocks: blocks, cooldown: 0)
        planned.race = RaceStep(plan: race.distance, week: profile.raceWeek, kilometers: race.kilometers, isLong: true, isFull: true, isRace: true)
        return planned
    }

    /// The longest run that still leaves legs fresh, in kilometers. It comes from the last weeks of each race plan.
    func easingLimit(for race: Race) -> Double? {
        let days = race.day - today
        guard let plan = RacePlan.plan(for: race.distance) else { return days < settings.easyDaysBeforeFiveK ? settings.easyRunBeforeFiveK : nil }
        if days < 7 { return plan.weeks.last?.easy.max() }
        let tapers = plan.weeks.filter { $0.kind == .taper }.map(\.long)
        return tapers.reversed().dropFirst(days / 7 - 1).first
    }

    /// The plan reached its race week before the race itself. One steady long run a week keeps the base,
    /// with a longer one every other week so the runner stays ready.
    var holdingKilometers: Double? {
        guard let race = comingRace, race.day > today, let plan = activePlan, plan.goal == race.distance else { return nil }
        return min(longest(days: 13) >= plan.readyAt - 0.05 ? plan.readyAt * 0.7 : plan.readyAt, limit)
    }
}

extension GuidanceEngine {
    /// Today's guidance on race day. Nil when the runner isn't ready or their body says no,
    /// and then the usual rules decide.
    func raceDay(_ day: DayContext, coach: RaceCoach, signs: [WarningSign]) -> Guidance? {
        guard let race = coach.comingRace, race.day == day.today, coach.isReady(forDistance: race.distance),
              day.log.checkIns[day.today] != .headCold, !day.log.results.contains(where: { $0.day == day.today }),
              !isLowSpell(day), (coach.daysSinceMarathon ?? .max) > settings.daysAfterMarathon else { return nil }
        // Nerves often spoil the last night's sleep, so one bad morning only adds a caution.
        let isWorn = signs.reduce(0) { $0 + $1.weight } >= settings.signsForWalk
        let run = coach.raceRun(race)
        let reason = isWorn
            ? "\(describe(signs)) That's common before a race. Start slower than planned, and it's always okay to skip it."
            : run.race.map(Self.reason) ?? ""
        return Guidance(rule: .raceDay, activity: .run(run), reason: reason, signs: signs)
    }

    /// Makes the last days before a race lighter. It only ever takes work away.
    func easing(_ guidance: Guidance, day: DayContext, coach: RaceCoach) -> Guidance {
        guard let race = coach.comingRace, race.day > day.today else { return guidance }
        let days = race.day - day.today
        var eased = guidance
        eased.rule = .easingOff
        switch guidance.activity {
        case .run, .strength:
            if days == 1 {
                (eased.rule, eased.activity) = (.raceTomorrow, .rest)
                eased.reason = "Your race is tomorrow. Rest your legs, eat normal meals with plenty of carbs, and pack your bag."
                return eased
            }
        default: return guidance
        }
        if case .strength = guidance.activity {
            guard days <= settings.noStrengthBeforeRace else { return guidance }
            (eased.activity, eased.reason) = (.walk(minutes: 20...30), "Your race is in \(days) days. A walk keeps your legs fresh.")
            return eased
        }
        guard case .run(let run) = guidance.activity, !run.hasWalkBreaks || run.style.isHard, let limit = coach.easingLimit(for: race) else { return guidance }
        let minutes = (limit * coach.pace).rounded(.down)
        let isLastWeek = days < 7
        guard Double(run.totalMinutes) > minutes || (isLastWeek && run.style.isHard) else { return guidance }
        // The walks at each end count toward the total.
        let (running, cooldown) = CoolDown.split(total: max(20, min(minutes, Double(run.totalMinutes))), style: .easy)
        eased.activity = .run(PlannedRun(name: "Easy run", blocks: [Block([Segment(.run, running)])], cooldown: cooldown))
        eased.reason = "Your race is in \(days) days. Shorter, easy runs help you arrive with fresh legs."
        return eased
    }
}

extension RunnerState {
    /// Changes only what the runner planned. The training plan follows their goal, not the race.
    mutating func setRace(_ race: Race?) { profile.race = race }

    public func isRaceDay(_ today: Day) -> Bool { profile.race?.day == today }

    /// A race that happened in the past few days and hasn't been reported.
    public func unreportedRace(today: Day) -> Race? {
        profile.race.flatMap { $0.day < today ? $0 : nil }
    }

    /// Whether a recorded run is long enough to be the race. A warm-up jog must not end race day.
    func couldBeRace(_ run: WorkoutRecord, _ race: Race) -> Bool {
        if let kilometers = run.kilometers { return kilometers >= race.kilometers * 0.9 }
        return run.minutes >= race.kilometers * 4
    }

    /// Forgets a race nobody reported, so an old one doesn't stay on Today.
    mutating func dropOldRace(today: Day) {
        if let race = profile.race, today - race.day > engine.settings.daysToReportRace { profile.race = nil }
    }

    /// The finish postcard, and the plan for this distance is complete.
    mutating func completeRace(_ race: Race) -> [Reward] {
        profile.race = nil
        if profile.racePlan == race.distance, let plan = RacePlan.plan(for: race.distance, moreRecovery: log.moreRecovery == true) {
            profile.raceWeek = plan.weeks.count
            profile.raceWeekStarted = race.day.adding(1)
        }
        guard let card = PostcardCatalog.raceFinish(race.distance) else { return [] }
        return profile.addPostcard(card, on: race.day, title: race.name)
    }

    /// For a race the runner reports a day or more later.
    public mutating func reportPastRace(finished: Bool, feeling: RunFeeling, today: Day) -> [Reward] {
        guard let race = unreportedRace(today: today) else { return [] }
        if !log.results.contains(where: { $0.day == race.day }) {
            let coach = engine.planner.coach(profile, log: log, history: history, today: race.day)
            let workout = history.workouts(.run, from: race.day, through: race.day).max { $0.minutes < $1.minutes }
            let result = RunResult(day: race.day, run: coach.raceRun(race), finishedEveryPart: finished, feeling: feeling, kilometers: workout?.kilometers)
            log.results.append(result)
            log.results.sort { $0.day < $1.day }
            let stamp = log.entries[race.day]?.suggested == .run ? profile.addStamp(.run, on: race.day) : []
            if finished {
                let firsts = PostcardCatalog.earnedMilestones(by: result, stretch: workout?.stretch, kilometers: workout?.kilometers)
                    .flatMap { profile.addPostcard($0, on: race.day) }
                return stamp + completeRace(race) + firsts
            }
            profile.race = nil
            return stamp
        }
        guard finished else { profile.race = nil; return [] }
        return completeRace(race)
    }
}
