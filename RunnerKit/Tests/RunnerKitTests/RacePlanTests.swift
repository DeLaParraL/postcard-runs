import Foundation
import Testing
@testable import RunnerKit

/// Runs a made-up runner forward day by day, doing whatever the app suggests.
private struct Journey {
    var state: RunnerState
    var pace: Double
    var training: [(day: Day, km: Double, longest: Double)] = []
    var runDays: [Day] = []
    var races: [Goal: Int] = [:]

    init(goal: Goal, pace: Double, moreRecovery: Bool = false, birthYear: Int = 1990, answer: AboutRunner.Answer = .notSaid, runs: [(ago: Int, km: Double)] = [], stage: Stage = .runWalk) {
        self.pace = pace
        var profile = RunnerProfile(goal: goal)
        profile.stage = stage
        profile.stageStarted = stage == .runWalk ? nil : today
        var log = TrainingLog()
        log.moreRecovery = moreRecovery
        log.about = AboutRunner(birthYear: birthYear, answer: answer)
        state = RunnerState(profile: profile, log: log, history: HealthHistory(workouts: runs.map {
            WorkoutRecord(day: today.adding(-$0.ago), kind: .run, minutes: $0.km * pace, kilometers: $0.km)
        }))
    }

    /// `skip` leaves out the runs on those days, as an illness or a holiday would.
    mutating func live(days: Range<Int>, skip: Range<Int> = 0..<0) {
        for index in days {
            let day = today.adding(index)
            guard case .run(let run) = state.refresh(today: day).guidance.activity, !skip.contains(index) else { continue }
            let coach = state.engine.planner.coach(state.profile, log: state.log, history: state.history, today: day)
            let km = Double(run.totalMinutes) / pace
            if run.race?.isRace == true { races[run.race!.plan] = index } else if run.race != nil { training.append((day, km, coach.longest())) }
            runDays.append(day)
            state.history.workouts.append(WorkoutRecord(day: day, kind: .run, minutes: Double(run.totalMinutes), kilometers: km))
            _ = state.refresh(today: day)
            _ = state.finishRun(finishedEveryPart: true, feeling: .good, today: day)
        }
    }
}

@Suite struct RacePlans {
    /// The published weeks, checked against the 10 percent rule.
    @Test(arguments: [false, true]) func everyWeekGrowsSlowly(moreRecovery: Bool) {
        for goal in [Goal.tenK, .halfMarathon, .marathon] {
            let plan = RacePlan.plan(for: goal, moreRecovery: moreRecovery)!
            var longs = [plan.base]
            for week in plan.weeks where week.kind != .race {
                #expect(week.long <= longs.suffix(4).max()! * 1.1 + 0.001, "\(goal) \(week)")
                #expect(week.easy.allSatisfy { $0 <= week.long })
                longs.append(week.long)
            }
            #expect(plan.weeks.last?.kind == .race && longs.max()! >= plan.readyAt)
            #expect(plan.runsPerWeek == (goal == .marathon ? 4 : 3) - (moreRecovery ? 1 : 0))
        }
    }

    /// From a first run to a marathon, for slow and quick runners, with and without more recovery.
    @Test(arguments: [5.5, 7.0, 8.0], [false, true]) func aNewRunnerCanReachAMarathonSafely(pace: Double, moreRecovery: Bool) {
        var j = Journey(goal: .marathon, pace: pace, moreRecovery: moreRecovery)
        j.live(days: 0..<800)
        #expect(j.races[.tenK] != nil && j.races[.halfMarathon] != nil && j.races[.marathon] != nil, "\(j.races) stage \(j.state.profile.stage)")
        #expect((j.races[.marathon] ?? 0) > 300, "a marathon is about a year away")
        for run in j.training { #expect(run.km <= run.longest * 1.1 + 0.2, "\(run)") }
        // Never more runs in any seven days than the plan allows.
        for day in j.runDays { #expect(j.runDays.filter { $0 <= day && day - $0 < 7 }.count <= 4) }
        #expect(j.state.profile.postcards.contains { $0.id == "first-marathon" })
        let race = today.adding(j.races[.marathon] ?? 0)
        #expect(!j.runDays.contains { $0 > race && $0 - race <= 10 }, "no running for ten days after a marathon")
    }

    /// Someone who would need far more than 3.5 hours for the long runs isn't sent into a marathon.
    @Test(arguments: [Goal.marathon, .runFarther]) func noTrainingRunPassesTheTimeLimit(goal: Goal) {
        var j = Journey(goal: goal, pace: 10)
        j.live(days: 0..<900)
        #expect(j.races[.marathon] == nil && !j.runDays.isEmpty)
        #expect(goal == .runFarther || j.races[.halfMarathon] != nil)
        #expect(j.state.log.results.allSatisfy { $0.run.race?.isRace == true || $0.run.segments.reduce(0) { $0 + $1.minutes } <= 210 })
    }

    @Test func aRunnerWithABaseStartsTheRightPlan() {
        let regular = (0..<12).map { (ago: 2 + $0 * 2, km: $0 == 2 ? 11.0 : 6.0) }
        for (goal, expected) in [(Goal.tenK, Goal.tenK), (.halfMarathon, .halfMarathon), (.marathon, .halfMarathon)] {
            var j = Journey(goal: goal, pace: 7, runs: regular, stage: .build)
            _ = j.state.refresh(today: today)
            #expect(j.state.profile.racePlan == expected, "\(goal)")
        }
        var new = Journey(goal: .marathon, pace: 7)
        _ = new.state.refresh(today: today)
        #expect(new.state.profile.racePlan == nil)
        var once = Journey(goal: .tenK, pace: 7, runs: [(3, 12)], stage: .steady)
        _ = once.state.refresh(today: today)
        #expect(once.state.profile.racePlan == nil, "one long run isn't a base")
    }

    @Test func timeOffShrinksTheNextLongRun() {
        let regular = (0..<12).map { (ago: 2 + $0 * 2, km: $0 == 2 ? 11.0 : 6.0) }
        for gap in [8, 16, 30, 45] {
            var j = Journey(goal: .halfMarathon, pace: 7, runs: regular, stage: .build)
            j.live(days: 0..<150, skip: 40..<(40 + gap))
            for run in j.training { #expect(run.km <= run.longest * 1.1 + 0.2, "gap \(gap): \(run)") }
        }
    }

    /// Age and sex change advice, never distance.
    @Test func ageAndSexDoNotChangeDistances() {
        func plan(_ year: Int, _ answer: AboutRunner.Answer) -> [Double] {
            let regular = (0..<12).map { (ago: 2 + $0 * 2, km: $0 == 2 ? 11.0 : 6.0) }
            var j = Journey(goal: .halfMarathon, pace: 7, birthYear: year, answer: answer, runs: regular, stage: .build)
            j.live(days: 0..<90)
            return j.training.map(\.km)
        }
        let first = plan(2005, .notSaid)
        for year in [1950, 1975, 2005] { for answer in AboutRunner.Answer.allCases { #expect(plan(year, answer) == first) } }
        for answer in AboutRunner.Answer.allCases { #expect(Set(WarningTip.all(for: answer).map(\.title)).count == 5, "everyone sees every warning") }
    }

    @Test func balanceWorkStartsAt65() {
        let full = normalHistory(runsDaysAgo: [2, 4, 6])
        let year = today.year
        #expect(guidance(history: full) { $0.about = AboutRunner(birthYear: year - 66) }.reason.contains("balance"))
        #expect(!guidance(history: full) { $0.about = AboutRunner(birthYear: year - 40) }.reason.contains("balance"))
    }

    @Test func aVerySlowMarathonRunnerIsToldToWait() {
        var profile = RunnerProfile(goal: .marathon)
        (profile.stage, profile.racePlan, profile.raceWeek, profile.raceWeekStarted) = (.build, .marathon, 15, today)
        let runs = (0..<12).map { WorkoutRecord(day: today.adding(-2 - $0 * 2), kind: .run, minutes: 200, kilometers: 20) }
        let state = RunnerState(profile: profile, history: HealthHistory(workouts: runs))
        #expect(state.engine.planner.next(profile, log: state.log, history: state.history, today: today).race == nil)
        #expect(GoalProgress(state, today: today).next?.contains("later date") == true)
    }

    @Test func changingTheGoalDropsThePlan() {
        let regular = (0..<12).map { (ago: 2 + $0 * 2, km: $0 == 2 ? 11.0 : 6.0) }
        var j = Journey(goal: .halfMarathon, pace: 7, runs: regular, stage: .build)
        j.live(days: 0..<20)
        #expect(j.state.profile.raceWeek > 0)
        j.state.profile.goal = .feelBetter
        _ = j.state.refresh(today: today.adding(21))
        #expect(j.state.profile.racePlan == nil && j.state.profile.raceWeek == 0)
    }
}

@MainActor @Suite struct PlanPage {
    @Test func everyGoalExplainsItself() async {
        for goal in Goal.allCases { for sample in [SampleData.experiencedRunner, .firstDay] {
            let app = SampleServices(sample).makeApp()
            app.choose(goal)
            app.tellAbout(AboutRunner(birthYear: 1970, answer: .female))
            app.finishScreening(needsDoctor: false)
            await app.chooseHealth(true)
            StartingPointViewModel(start: app.startingPoint!, app: app).begin(.suggested)
            let page = PlanViewModel(app: app)
            #expect(!page.overview.isEmpty && !page.personal.isEmpty && page.warnings.count == 5)
            #expect((page.doctorNote != nil) == [.marathon, .getFitter].contains(goal))
            #expect(page.weeks.isEmpty == (RacePlan.plan(for: goal) == nil && goal != .getFitter))
            #expect(!page.progress.line.isEmpty)
            app.setMoreRecovery(true)
            if let week = page.weeks.first(where: \.isNow) { #expect(week.id == 1) }
        }}
    }
}

@Suite struct VO2MaxPlans {
    private func builder(moreRecovery: Bool = false) -> Journey {
        var j = Journey(goal: .getFitter, pace: 8, moreRecovery: moreRecovery, runs: stride(from: 2, through: 40, by: 3).map { ($0, 3.75) }, stage: .build)
        for index in j.state.history.workouts.indices { j.state.history.workouts[index].stretch = RunStretch(minutes: 30, kilometers: 3.75) }
        return j
    }
    private func hardDays(_ j: Journey) -> [Day] { j.state.log.results.filter { $0.run.style == .faster }.map(\.day) }

    @Test func theWeeksMatchTheResearchDraft() {
        #expect(VO2MaxPlan.weeks.map { Double($0.repeats) * $0.hard } == [6, 8, 10, 4, 12, 12, 15, 6, 12, 16, 16, 8])
        #expect([0, 11, 12, 15, 16].map(VO2MaxPlan.index) == [0, 11, 8, 11, 8])
        for (index, week) in VO2MaxPlan.weeks.enumerated() {
            let before = VO2MaxPlan.weeks[max(0, index - 4)...index].dropLast().map(\.longerRun).max() ?? 30
            #expect(week.longerRun <= (before * 1.1).rounded(.down))
            let run = week.session(week: index)
            #expect(run.segments.filter { $0.kind == .quick }.count == week.repeats && run.segments.last?.kind == .quick)
        }
    }

    @Test(arguments: [false, true]) func twelveWeeksGoAsPlanned(moreRecovery: Bool) {
        var j = builder(moreRecovery: moreRecovery)
        j.live(days: 0..<112)
        let hard = hardDays(j)
        #expect(hard.count >= 12, "\(hard.count)")
        #expect(j.state.log.results.filter { $0.run.style == .faster }.prefix(12).map { $0.run.fitness!.week } == Array(0..<12))
        for (a, b) in zip(hard, hard.dropFirst()) { #expect(b - a >= 7) }
        for day in j.runDays { #expect(j.runDays.filter { $0 <= day && day - $0 < 7 }.count <= (moreRecovery ? 2 : 3)) }
        for r in j.state.log.results where r.run.style.isHard { #expect(!j.runDays.contains(r.day.adding(1))) }
        // The longer run grows with the plan and never by more than 10 percent.
        let longer = j.state.log.results.filter { $0.run.style == .longer }.map(\.nonstopMinutes)
        #expect(longer.contains(45) && longer.count >= 10, "\(longer)")
        for (index, minutes) in longer.enumerated() { #expect(minutes <= max(30, longer[..<index].max() ?? 30) * 1.1) }
    }

    /// From a first run: no hard session until the runner has a base.
    @Test func aNewRunnerBuildsABaseFirst() {
        var j = Journey(goal: .getFitter, pace: 8)
        j.live(days: 0..<260)
        let first = hardDays(j).first
        #expect(first != nil && first! - today > 90, "\(String(describing: first))")
        #expect(j.state.profile.fitnessWeek >= 10)
    }

    @Test func timeOffStepsBack() {
        func afterBreak(_ days: Int) -> (before: Int, j: Journey) {
            var j = builder()
            j.live(days: 0..<50)
            let before = j.state.profile.fitnessWeek
            j.live(days: 50..<120, skip: 50..<(50 + days))
            return (before, j)
        }
        let short = afterBreak(20), long = afterBreak(40), weekOff = afterBreak(9)
        func next(_ j: Journey) -> (day: Day, week: Int)? {
            j.state.log.results.first { $0.run.style == .faster && $0.day - today >= 50 }.map { ($0.day, $0.run.fitness!.week) }
        }
        #expect(next(weekOff.j)?.week == weekOff.before)
        #expect(next(short.j)?.week == short.before - 2)
        #expect(next(long.j)?.week == 0 && next(long.j)!.day - today >= 50 + 40 + 14)
    }

    @Test func aTiredDayOrAToughSessionWaits() {
        var j = builder()
        j.live(days: 0..<30)
        let week = j.state.profile.fitnessWeek
        // One poor night on a day the hard session was due.
        var due = today.adding(30)
        while true {
            var copy = j.state
            if case .run(let run) = copy.refresh(today: due).guidance.activity, run.style == .faster { break }
            j.live(days: (due - today)..<(due - today + 1))
            due = due.adding(1)
        }
        j.state.history.sleepHours[due] = 5.5
        guard case .run(let gentle) = j.state.refresh(today: due).guidance.activity else { Issue.record("expected a run"); return }
        #expect(gentle.style == .easy && gentle.longestNonstop <= 30)
        // A session that felt very hard comes again, a week later.
        j.state.history.sleepHours[due] = nil
        _ = j.state.refresh(today: due)
        let now = j.state.profile.fitnessWeek
        #expect(now >= week)
        _ = j.state.finishRun(finishedEveryPart: true, feeling: .veryHard, today: due)
        #expect(j.state.profile.fitnessWeek == now)
        j.live(days: (due - today + 1)..<(due - today + 15))
        let after = j.state.log.results.first { $0.run.style == .faster && $0.day > due }
        #expect(after?.run.fitness?.week == now && after!.day - due >= 7)
    }
}
