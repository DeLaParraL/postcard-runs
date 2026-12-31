import Foundation

/// The runner's whole day as plain values. Every change goes through here,
/// so the game rules can be tested without a screen, a Watch or a clock.
public struct RunnerState: Sendable {
    public var profile: RunnerProfile
    public var log: TrainingLog
    public var history: HealthHistory
    public var engine: GuidanceEngine

    public init(profile: RunnerProfile = .init(), log: TrainingLog = .init(), history: HealthHistory = .init(), engine: GuidanceEngine = .init()) {
        self.profile = profile
        self.log = log
        self.history = history
        self.engine = engine
    }

    /// Works out today's guidance and notes what it was, so the stamp can be judged against it later.
    public mutating func refresh(today: Day) -> (guidance: Guidance, rewards: [Reward]) {
        if log.shoes != nil {
            let runs = runsForShoes()
            log.shoes?.count(runs)
        }
        dropOldRace(today: today)
        var rewards = moveToBuildIfReady(today: today)
        profile = engine.planner.coach(profile, log: log, history: history, today: today).updatedProfile()
        noteUnseenDays(today: today)
        let guidance = applyingChange(to: engine.guidance(for: DayContext(today: today, profile: profile, log: log, history: history)), today: today)

        if guidance.rule != .alreadyDone, !profile.hasStamp(on: today) {
            var entry = DayEntry(suggested: guidance.activity.kind)
            if case .run(let run) = guidance.activity { entry.run = run }
            entry.movesPlanForward = guidance.rule == .nextRun && guidance.change == nil
            entry.heldBackBySigns = [.manySigns, .someSigns].contains(guidance.rule) && guidance.signs.count >= engine.settings.signsForWalk
            // Keep a run the runner chose over the advice.
            if entry.run == nil, guidance.canChooseRun { entry.run = log.entries[today]?.run }
            log.entries[today] = entry
        }

        // A walk or strength day can be earned by doing it, straight from Health. Going by what was suggested
        // means that an extra run, or opening the app a day late, doesn't lose the stamp.
        if ![.getHelp, .seeDoctor].contains(guidance.activity.kind) {
            for day in recentDays(today: today) + [today] {
                switch log.entries[day]?.suggested {
                case .walk where didWorkout(.walk, atLeast: 20, on: day): rewards += profile.addStamp(.walk, on: day)
                case .strength where didWorkout(.strength, atLeast: 15, on: day): rewards += profile.addStamp(.strength, on: day)
                default: break
                }
            }
        }
        if guidance.activity.kind != .getHelp { rewards += addCarePostcards(today: today) }
        return (guidance, rewards)
    }

    /// The days before today that can still be reported, oldest first.
    private func recentDays(today: Day) -> [Day] {
        (1...engine.settings.daysToReportRun).reversed().map { today.adding(-$0) }
    }

    /// When someone runs before opening the app, today or yesterday, works out what the app would have said.
    /// The run then earns its stamp if it was a good day to run, but the plan waits, because nobody saw it.
    private mutating func noteUnseenDays(today: Day) {
        guard let first = log.entries.keys.min() else { return }
        for day in [today.adding(-1), today] where log.entries[day] == nil && day > first && !runsRecorded(on: day).isEmpty {
            var before = history
            before.workouts.removeAll { $0.day >= day && $0.kind == .run }
            let answer = engine.guidance(for: DayContext(today: day, profile: profile, log: log, history: before))
            log.entries[day] = DayEntry(suggested: answer.activity.kind)
        }
    }

    /// The run to ask about: one from the past few days that the app suggested, or any run today.
    public func runWaitingForFeedback(today: Day) -> WorkoutRecord? {
        for day in recentDays(today: today) where log.entries[day]?.suggested == .run || log.entries[day]?.run != nil {
            // The race page asks about a race that is over. After midnight, a split run has no second half to wait for.
            if profile.race?.day != day, let run = unreportedRun(on: day) { return run }
        }
        return isBetweenHalves(today: today) ? nil : unreportedRun(on: today)
    }

    private func unreportedRun(on day: Day) -> WorkoutRecord? {
        guard !log.results.contains(where: { $0.day == day }) else { return nil }
        return runsRecorded(on: day).filter { run in
            guard let race = profile.race, race.day == day else { return true }
            return couldBeRace(run, race)
        }.max { $0.minutes < $1.minutes }
    }

    /// `today` is the day of the run, which can be a few days ago.
    /// On race day, `finishedEveryPart` means they finished the race.
    public mutating func finishRun(finishedEveryPart: Bool, feeling: RunFeeling, today: Day) -> [Reward] {
        guard !log.results.contains(where: { $0.day == today }) else { return [] }
        let entry = log.entries[today]
        let isComeback = daysAwayBefore(today).map { $0 >= RunnerProfile.comebackDays } ?? false
        let workout = history.workouts(.run, from: today, through: today).max { $0.minutes < $1.minutes }
        // A run the app didn't plan counts only what the Watch measured, which is in the workout.
        let unplanned = PlannedRun(name: "Your own run", warmup: 0, blocks: [Block([Segment(.walk, workout?.minutes ?? 0)])], cooldown: 0)
        let race = profile.race.flatMap { $0.day == today ? $0 : nil }
        // The race counts as the race even when the app suggested something gentler.
        let raceRun = race.map { engine.planner.coach(profile, log: log, history: history, today: today).raceRun($0) }
        let result = RunResult(day: today, run: raceRun ?? entry?.run ?? unplanned, finishedEveryPart: finishedEveryPart && (race != nil || entry?.run != nil),
                               feeling: feeling, kilometers: workout?.kilometers)
        log.results.append(result)
        log.results.sort { $0.day < $1.day }
        if feeling == .veryHard { (log.easyTarget, log.skipsRepeats) = (nil, nil) }

        // Only a day that suggested a run gives a stamp for running, so the game never argues with the advice.
        var rewards = entry?.suggested == .run ? profile.addStamp(.run, on: today) : []
        for card in PostcardCatalog.earnedMilestones(by: result, stretch: workout?.stretch, kilometers: workout?.kilometers) { rewards += profile.addPostcard(card, on: today) }
        if isComeback, let card = PostcardCatalog.postcard(id: "care-comeback") { rewards += profile.addPostcard(card, on: today) }
        rewards += addCarePostcards(today: today)

        if let race {
            if result.finishedEveryPart { rewards += completeRace(race) } else { profile.race = nil }
            return rewards
        }
        if entry?.movesPlanForward == true, result.finishedEveryPart, let step = result.run.race,
           step.isLong, step.plan == profile.racePlan, step.week == profile.raceWeek {
            if step.isFull { profile.raceWeek += 1 }
            profile.raceWeekStarted = today.adding(1)
        }
        if entry?.movesPlanForward == true, result.finishedEveryPart, let step = result.run.fitness, step.isHard {
            // A very hard session still needs its week of recovery, but the same week comes again.
            profile.fitnessWeek = feeling == .veryHard ? step.week : step.week + 1
            profile.lastHardRun = feeling == .veryHard ? profile.lastHardRun : today
        }
        if entry?.movesPlanForward == true, result.finishedEveryPart, profile.stage == .runWalk {
            profile.planPosition = nextPosition(feeling: feeling)
            log.skipsRepeats = nil
            if profile.planPosition >= RunPlanner.runWalkPlan.count {
                profile.stage = .steady
                profile.stageStarted = today
                rewards.append(.newStage(.steady))
            }
        }
        return rewards
    }

    /// Resting is allowed on any day without a stamp or a run, whatever the app suggested.
    public func canRest(today: Day) -> Bool {
        guard !profile.hasStamp(on: today), !ranToday(today), let suggested = log.entries[today]?.suggested else { return false }
        return ![.done, .getHelp].contains(suggested)
    }

    private func ranToday(_ today: Day) -> Bool {
        log.results.contains { $0.day == today } || unreportedRun(on: today) != nil || isBetweenHalves(today: today)
    }

    /// Resting is enough for the stamp. The plan keeps its place, so nothing is missed.
    public mutating func rest(today: Day) -> [Reward] {
        guard canRest(today: today) else { return [] }
        log.restDays = (log.restDays ?? []) + [today]
        log.entries[today]?.run = nil
        log.entries[today]?.movesPlanForward = false
        return profile.addStamp(.rest, on: today) + addCarePostcards(today: today)
    }

    /// Days between today and the last run before it.
    private func daysAwayBefore(_ today: Day) -> Int? {
        let measured = history.workouts.filter { $0.kind == .run && $0.day < today }.map(\.day)
        let reported = log.results.map(\.day).filter { $0 < today }
        return (measured + reported).max().map { today - $0 }
    }

    /// Postcards for resting, learning and trying a bit of everything. They wait while a health warning is showing.
    private mutating func addCarePostcards(today: Day) -> [Reward] {
        guard log.checkIns[today] != .emergency, log.entries[today]?.suggested != .getHelp else { return [] }
        var ids: [String] = []
        if profile.stamps.filter({ $0.source == .rest }).count >= 5 { ids.append("care-rest") }
        if profile.lessonsRead.count >= 5 { ids.append("care-lessons") }
        if Set(["refuel", "eating-enough"]).isSubset(of: profile.lessonsRead) { ids.append("care-food") }
        if Set(profile.stamps.map(\.source)).count == Stamp.Source.allCases.count { ids.append("care-every-kind") }
        ids += steadyPostcards(today: today)
        var rewards = ids.compactMap(PostcardCatalog.postcard(id:)).flatMap { profile.addPostcard($0, on: today) }
        if profile.postcards.count >= 25, let card = PostcardCatalog.postcard(id: "cards-25") { rewards += profile.addPostcard(card, on: today) }
        return rewards
    }

    /// Everything earned by keeping at it, and the secrets. A missed day never takes one away.
    private func steadyPostcards(today: Day) -> [String] {
        let stamps = profile.stamps
        guard let first = stamps.first?.day else { return [] }
        let runs = stamps.filter { $0.source == .run }.count, dates = stamps.map { DayPictures.monthDay($0.day) }
        let months = Set(dates.map { $0 / 100 })
        let sets = stride(from: 0, to: stamps.count / RunnerProfile.stampsPerPostcard * RunnerProfile.stampsPerPostcard, by: RunnerProfile.stampsPerPostcard)
            .map { Set(stamps[$0..<($0 + RunnerProfile.stampsPerPostcard)].map(\.source)) }
        let keptGoal = profile.goalSince.map { since in today - since >= 56 && stamps.filter { $0.day >= since }.count >= 16 } ?? false
        let checks: [(String, Bool)] = [
            ("hard-1", log.results.contains { $0.finishedEveryPart && $0.run.style == .faster }),
            ("runs-10", runs >= 10), ("runs-25", runs >= 25), ("runs-50", runs >= 50), ("runs-100", runs >= 100),
            ("stamps-50", stamps.count >= 50), ("stamps-100", stamps.count >= 100),
            ("month-in", today - first >= 30 && stamps.count >= 12),
            ("goal-kept", keptGoal),
            ("one-year", today - first >= 365 && months.count == 12),
            ("new-year", dates.contains(101)), ("halloween", dates.contains(1031)), ("leap-day", dates.contains(229)),
            ("midsummer", dates.contains { (620...622).contains($0) }),
            ("four-seasons", Set(months.map { $0 % 12 / 3 }).count == 4),
            ("every-weekday", Set(stamps.map { $0.day.number.quotientAndRemainder(dividingBy: 7).remainder }).count == 7),
            ("five-holidays", stamps.filter { $0.picture.isHoliday }.count >= 5),
            ("ten-gold", stamps.filter(\.isGold).count >= 10),
            ("all-lessons", Set(LessonLibrary.all.map(\.id)).isSubset(of: profile.lessonsRead)),
            ("full-house", sets.contains { $0.count == RunnerProfile.stampsPerPostcard }),
            ("full-moon", stamps.contains { $0.day.hasFullMoon }),
            ("new-goal", profile.goalSince.map { $0 > first } ?? false),
        ]
        return checks.filter(\.1).map(\.0)
    }

    /// Rest days in a row up to today.
    public func restDaysInARow(today: Day) -> Int {
        let days = Set(log.restDays ?? [])
        var count = 0
        while days.contains(today.adding(-count)) { count += 1 }
        return count
    }

    public enum LessonPrize: Sendable { case stamp, goldEdge, none }

    /// What finishing a lesson would add today.
    public func lessonPrize(today: Day) -> LessonPrize {
        if let stamp = profile.stamp(on: today) { return stamp.source == .rest && !stamp.isGold ? .goldEdge : .none }
        guard let suggested = log.entries[today]?.suggested else { return .none }
        return [.rest, .walk, .strength, .seeDoctor].contains(suggested) ? .stamp : .none
    }

    public mutating func finishLesson(_ id: String, today: Day) -> [Reward] {
        var rewards: [Reward] = []
        switch lessonPrize(today: today) {
        case .stamp where log.entries[today]?.suggested == .rest && canRest(today: today):
            // Learning on a rest day counts as resting too, so it earns the stamp and the edge at once.
            rewards = rest(today: today)
            makeGold(today)
        case .stamp:
            rewards = profile.addStamp(.lesson, on: today)
        case .goldEdge:
            makeGold(today)
            rewards = [.goldEdge(filled: profile.stampsOnCard == 0 ? RunnerProfile.stampsPerPostcard : profile.stampsOnCard)]
        case .none: break
        }
        // Move it to the end, so the lesson read longest ago comes first when all are read.
        profile.lessonsRead.removeAll { $0 == id }
        profile.lessonsRead.append(id)
        return rewards + addCarePostcards(today: today)
    }

    /// A guided strength routine. It earns the stamp on a day that suggested strength.
    public mutating func finishStrength(today: Day) -> [Reward] {
        if log.strengthDays?.contains(today) != true { log.strengthDays = (log.strengthDays ?? []) + [today] }
        guard log.entries[today]?.suggested == .strength else { return [] }
        return profile.addStamp(.strength, on: today) + addCarePostcards(today: today)
    }

    private mutating func makeGold(_ day: Day) {
        guard let index = profile.stamps.firstIndex(where: { $0.day == day }) else { return }
        profile.stamps[index].isGold = true
    }

    /// Runs anyway on a walk, strength or rest day. It repeats a known run and never moves the plan on.
    public mutating func chooseRun(today: Day) -> PlannedRun? {
        let day = DayContext(today: today, profile: profile, log: log, history: history)
        guard engine.guidance(for: day).canChooseRun, var entry = log.entries[today] else { return nil }
        let run = engine.planner.repeating(profile, log: log, history: history, daysSinceRun: day.daysSinceRun, today: today)
        entry.run = run
        entry.movesPlanForward = false
        log.entries[today] = entry
        return run
    }

    public mutating func answer(_ checkIn: CheckIn, today: Day) {
        log.checkIns[today] = checkIn
        if checkIn == .emergency { log.needsDoctor = true }
    }

    public var showsNumbers: Bool {
        switch profile.detail {
        case .simple: false
        case .full: true
        case .automatic: profile.stage > .runWalk || record.longestNonstop() >= engine.settings.numbersAppearAtMinutes
        }
    }

    private func didWorkout(_ kind: WorkoutRecord.Kind, atLeast minutes: Int, on day: Day) -> Bool {
        history.workouts(kind, from: day, through: day).reduce(0) { $0 + $1.minutes } >= Double(minutes)
    }

    private mutating func moveToBuildIfReady(today: Day) -> [Reward] {
        let settings = engine.settings
        guard profile.stage == .steady, let started = profile.stageStarted, today - started >= settings.steadyDays else { return [] }
        let windowStart = today.adding(-settings.steadyDays)
        let runs = log.results.filter { $0.day >= windowStart }.count
        let hadPain = log.checkIns.contains { $0.key >= windowStart && $0.value == .pain }
        guard runs >= settings.steadyRunsNeeded, !hadPain else { return [] }
        profile.stage = .build
        profile.stageStarted = today
        return [.newStage(.build)]
    }
}
