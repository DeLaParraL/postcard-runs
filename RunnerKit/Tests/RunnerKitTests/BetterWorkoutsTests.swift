import Foundation
import Testing
@testable import RunnerKit

private func state(_ stage: Stage = .steady, goal: Goal = .firstFiveK, results: [RunResult], edit: (inout RunnerState) -> Void = { _ in }) -> RunnerState {
    var state = RunnerState(profile: RunnerProfile(goal: goal), history: normalHistory(runsDaysAgo: results.map { today - $0.day }))
    state.profile.stage = stage
    state.log.results = results.sorted { $0.day < $1.day }
    edit(&state)
    return state
}
private let easyThree = [result(daysAgo: 7, feeling: .easy), result(daysAgo: 5, feeling: .easy), result(daysAgo: 3, feeling: .easy)]
private func run(_ state: inout RunnerState) -> PlannedRun? {
    if case .run(let run) = state.refresh(today: today).guidance.activity { run } else { nil }
}

@Suite struct ChangingARun {
    @Test func everySessionFitsTheTimeAsked() {
        let runs = RunPlanner.runWalkPlan + VO2MaxPlan.weeks.enumerated().map { $1.session(week: $0) }
            + [35.0, 60, 100, 150].map { PlannedRun(name: "Long", style: .longer, blocks: [Block([Segment(.run, $0)])]) }
        for run in runs {
            for total in [15, 20, 30, 45, 60] where total <= run.totalMinutes - 5 {
                let short = run.shorter(total: total)
                #expect(short.totalMinutes <= total && short.totalMinutes >= total - 5, "\(run.name) in \(total): \(short.steps)")
                #expect(short.warmup == 5 && short.cooldown >= 5 && (run.style == .faster || short.longestNonstop <= run.longestNonstop))
                #expect(short.mainMinutes >= 1 && short.segments.contains { $0.kind != .walk })
            }
        }
    }

    @Test func aShortenedSessionEarnsAFullStampAndComesBack() {
        var state = state(.runWalk, results: [result(daysAgo: 3, RunPlanner.runWalkPlan[4])]) { $0.profile.planPosition = 5 }
        let planned = run(&state)
        #expect(planned == RunPlanner.runWalkPlan[5])
        let changed = state.changeRun(.shorter(15), today: today)
        #expect(changed)
        let short = run(&state)
        #expect(short!.totalMinutes <= 15 && short?.change == .shorter(15))
        let stamps = state.profile.stamps.count
        _ = state.finishRun(finishedEveryPart: true, feeling: .good, today: today)
        #expect(state.profile.stamps.count == stamps + 1 && state.profile.stamps.last?.source == .run)
        #expect(state.profile.planPosition == 5, "the session repeats")
        let late = state.changeRun(.easier, today: today)
        #expect(!late, "too late to change it")
    }

    @Test func aChangeCanBeUndone() {
        var state = state(results: [result(daysAgo: 3)])
        let planned = run(&state)
        state.changeRun(.walk, today: today)
        let walk = state.refresh(today: today).guidance
        #expect(walk.activity.kind == .walk && !walk.canChooseRun && state.log.entries[today]?.suggested == .walk)
        state.changeRun(nil, today: today)
        let next1 = run(&state)
        #expect(next1 == planned && state.log.entries[today]?.movesPlanForward == true)
    }

    @Test func illnessWinsOverAChange() {
        var state = state(results: [result(daysAgo: 3)])
        state.changeRun(.shorter(20), today: today)
        state.answer(.illness, today: today)
        let guidance = state.refresh(today: today).guidance
        #expect(guidance.activity == .rest && guidance.change == nil)
    }

    @Test func easierIsAlwaysLess() {
        for position in 0..<27 {
            let state = state(.runWalk, results: []) { $0.profile.planPosition = position }
            let run = RunPlanner.runWalkPlan[position]
            guard case .run(let easier) = state.activity(.easier, instead: run) else { Issue.record("no run"); return }
            #expect(easier.mainMinutes < run.mainMinutes && easier.mainMinutes > 0, "session \(position)")
        }
        let hard = VO2MaxPlan.weeks[10].session(week: 10)
        if case .run(let easier) = state(.build, goal: .getFitter, results: []).activity(.easier, instead: hard) { #expect(easier.style == .easy && !easier.segments.contains { $0.kind == .quick }) }
    }

    @Test func aSplitRunNeedsBothHalvesOrTheRunnersWord() {
        var state = state(results: [result(daysAgo: 3)])
        state.changeRun(.split, today: today)
        let half = run(&state)!
        #expect(half.mainMinutes == 15)
        state.history.workouts.append(WorkoutRecord(day: today, kind: .run, minutes: 25))
        let next2 = run(&state)
        #expect(state.isBetweenHalves(today: today) && next2 == half, "the second half is offered")
        #expect(state.runWaitingForFeedback(today: today) == nil && !state.canRest(today: today))
        state.history.workouts.append(WorkoutRecord(day: today, kind: .run, minutes: 24))
        #expect(state.runWaitingForFeedback(today: today) != nil && !state.isBetweenHalves(today: today))
        _ = state.finishRun(finishedEveryPart: true, feeling: .good, today: today)
        #expect(state.log.results.last?.nonstopMinutes == 15, "two halves aren't one long run")
        #expect(state.profile.stamps.last?.source == .run)
    }

    @Test func hardAndRaceRunsAreNotSplit() {
        #expect(VO2MaxPlan.weeks[3].session(week: 3).half(minimum: 10) == nil)
        #expect(RunPlanner.easy(18).half(minimum: 10) == nil)
        var race = SampleData.raceDay.state(today: today)
        _ = race.refresh(today: today)
        let changed = race.changeRun(.walk, today: today)
        #expect(race.shorterOptions(today: today).isEmpty && !changed)
    }

    @Test func aShortenedHardSessionKeepsItsWeek() {
        var state = SampleData.vo2Plan.state(today: today)
        let next3 = run(&state)
        #expect(next3?.style == .faster)
        state.changeRun(.shorter(30), today: today)
        let next4 = run(&state)
        #expect(next4!.style == .faster)
        _ = state.finishRun(finishedEveryPart: true, feeling: .good, today: today)
        #expect(state.profile.fitnessWeek == 5)
    }
}

@Suite struct SteppingUp {
    @Test func threeEasyRunsMakeAnOffer() {
        var state = state(results: easyThree)
        let next5 = run(&state)
        #expect(next5?.mainMinutes == 30)
        #expect(state.stepUpOffer(today: today) == .longerEasy(minutes: 33, from: 30))
        state.answerStepUp(true, today: today)
        let next6 = run(&state)
        #expect(next6?.mainMinutes == 33 && state.stepUpOffer(today: today) == nil)
        _ = state.finishRun(finishedEveryPart: true, feeling: .veryHard, today: today)
        #expect(state.log.easyTarget == nil, "a tough run takes the step back")
    }

    @Test func sayingNoChangesNothing() {
        var state = state(results: easyThree)
        state.answerStepUp(false, today: today)
        let next7 = run(&state)
        #expect(next7?.mainMinutes == 30 && state.stepUpOffer(today: today) == nil)
    }

    @Test func noOfferWithoutThreeFullEasyRunsAndGoodRecovery() {
        #expect(state(results: Array(easyThree.dropFirst())).stepUpOffer(today: today) == nil)
        #expect(state(results: easyThree.dropLast() + [result(daysAgo: 3)]).stepUpOffer(today: today) == nil)
        var short = RunPlanner.easy(20)
        short.change = .shorter(30)
        #expect(state(results: easyThree.dropLast() + [result(daysAgo: 3, short, feeling: .easy)]).stepUpOffer(today: today) == nil)
        #expect(state(results: easyThree) { $0.log.checkIns[today] = .tiredOrSore }.stepUpOffer(today: today) == nil)
        #expect(state(results: easyThree) { $0.log.checkIns[today.adding(-9)] = .pain }.stepUpOffer(today: today) == nil)
        #expect(state(results: easyThree) { $0.history.sleepHours[today] = 5 }.stepUpOffer(today: today) == nil)
        #expect(state(results: easyThree) { $0.log.moreRecovery = true }.stepUpOffer(today: today) == nil)
    }

    /// Accepting every offer must still never break the 10 percent limit.
    @Test func alwaysSayingYesStaysWithinTheLimit() {
        var state = state(results: easyThree), day = today, longest = 30.0, offers = 0
        for _ in 0..<60 {
            for ago in 0..<3 { state.history.restingHeartRate[day.adding(-ago)] = 64; state.history.sleepHours[day.adding(-ago)] = 7.5; state.history.heartRateVariability[day.adding(-ago)] = 48 }
            if state.stepUpOffer(today: day) != nil { offers += 1; state.answerStepUp(true, today: day) }
            if case .run(let run) = state.refresh(today: day).guidance.activity {
                #expect(run.mainMinutes <= (longest * 1.1 + 0.001).rounded(.down) && run.mainMinutes <= 60)
                longest = max(longest, run.mainMinutes)
                state.history.workouts.append(WorkoutRecord(day: day, kind: .run, minutes: Double(run.totalMinutes)))
                _ = state.finishRun(finishedEveryPart: true, feeling: .easy, today: day)
            }
            day = day.adding(1)
        }
        #expect(offers >= 3)
    }

    @Test func beginnersDoASessionOnceAndMoveOn() {
        let done = [7, 5, 3].enumerated().map { result(daysAgo: $1, RunPlanner.runWalkPlan[$0], feeling: .easy) }
        var state = state(.runWalk, results: done) { $0.profile.planPosition = 3 }
        #expect(state.stepUpOffer(today: today) == .moveOnSooner)
        state.answerStepUp(true, today: today)
        let next8 = run(&state)
        #expect(next8 == RunPlanner.runWalkPlan[3], "never skips a session it hasn't done")
        _ = state.finishRun(finishedEveryPart: true, feeling: .good, today: today)
        #expect(state.profile.planPosition == 6 && state.log.skipsRepeats == nil)
    }
}

@Suite struct NewKindsOfRuns {
    @Test func theyWaitForThirtyMinutes() {
        #expect(state(results: [result(daysAgo: 3)]).varieties(today: today) == RunVariety.allCases)
        #expect(state(results: [result(daysAgo: 3, RunPlanner.easy(28))]).varieties(today: today).isEmpty)
        #expect(state(.runWalk, results: [result(daysAgo: 3)]).varieties(today: today).isEmpty)
        #expect(state(results: [result(daysAgo: 3)]) { $0.log.usesTreadmill = true }.varieties(today: today).isEmpty)
    }

    @Test func oneAWeekAndOneHardSession() {
        var new = RunPlanner.easy(30).turned(into: .pickups)
        new.change = .new(.pickups)
        #expect(state(results: [result(daysAgo: 6), result(daysAgo: 3, new)]).varieties(today: today).isEmpty)
        let long = PlannedRun(name: "Longer run", style: .longer, blocks: [Block([Segment(.run, 33)])])
        #expect(state(.build, results: [result(daysAgo: 3, long, km: 6)]).varieties(today: today) == [.pickups])
    }

    @Test(arguments: RunVariety.allCases) func aNewRunIsNeverLonger(variety: RunVariety) {
        for minutes in [25.0, 30, 33, 45, 60] {
            let run = RunPlanner.easy(minutes), new = run.turned(into: variety)
            #expect(new.mainMinutes <= run.mainMinutes && new.totalMinutes <= run.totalMinutes + 5)
        }
    }

    @Test func choosingOneReplacesTodaysRun() {
        var state = state(results: [result(daysAgo: 3)])
        let changed = state.changeRun(.new(.play), today: today)
        #expect(changed)
        let play = run(&state)!
        #expect(play.name == "Play run" && play.style.isHard && play.steps.count == 2)
        #expect(RunFeel(play).limit == nil, "no zone, so the Watch never says to ease off")
        _ = state.finishRun(finishedEveryPart: true, feeling: .good, today: today)
        let tomorrow = state.engine.guidance(for: DayContext(today: today.adding(1), profile: state.profile, log: state.log, history: state.history))
        #expect(tomorrow.activity.kind != .run, "a day off follows")
    }
}

@Suite struct GuidedMoves {
    private let routines = [StrengthRoutine.next(done: 0, balance: false), .next(done: 1, balance: false), .next(done: 1, balance: true)]

    @Test func aRoutineTakesFifteenMinutes() {
        for routine in routines {
            var session = MoveSession(routine), seconds = 0
            #expect(session.minutes == 15)
            while !session.isFinished { session.tick(); seconds += 1 }
            #expect(seconds == 12 * 40 + 11 * 35)
        }
        #expect((3...5).contains(MoveSession.stretches.minutes))
        #expect(routines[2].moves.contains { $0.id == "balance" })
    }

    @Test func everyStrengthMoveHasAnEasierVersion() {
        #expect(routines.flatMap(\.moves).allSatisfy { $0.easier != nil && $0.easier?.poses != $0.usual.poses })
    }

    @Test func goingBackAndPausing() {
        var session = MoveSession(routines[0])
        session.isPaused = true
        session.tick()
        #expect(session.secondsLeft == 40)
        session.isPaused = false
        session.advance()
        #expect(session.isResting && session.number == 2 && !session.canFinishEarly)
        session.back()
        #expect(!session.isResting && session.number == 1)
    }

    /// Feet and hips must stay on the ground and inside the picture.
    @Test func picturesFitTheirFrame() {
        let moves = Exercise.stretches + routines.flatMap(\.moves)
        for pose in moves.flatMap({ $0.usual.poses + ($0.easier?.poses ?? []) }) {
            let points = pose.joints.all, low = points.map(\.y).min()!, xs = points.map(\.x)
            #expect(low >= 0.029 && points.map(\.y).max()! < 1.2 && xs.max()! - xs.min()! < 1.2)
        }
    }

    @Test func finishingEarnsTheStrengthStamp() {
        var state = SampleData.strengthDay.state(today: today)
        let kind = state.refresh(today: today).guidance.activity.kind
        let rewards = state.finishStrength(today: today)
        #expect(kind == .strength && !rewards.isEmpty && state.profile.stamps.last?.source == .strength)
        // Two days with the app count like two recorded on a Watch.
        state = SampleData.strengthDay.state(today: today)
        state.log.strengthDays = [today.adding(-3), today.adding(-1)]
        let next = state.refresh(today: today).guidance.activity.kind
        #expect(next == .walk)
    }
}

@MainActor @Suite struct BetterWorkoutScreens {
    private func open(_ sample: SampleData) async -> (AppModel, SampleServices, TodayViewModel) {
        let services = SampleServices(sample), app = services.makeApp()
        await app.refresh()
        return (app, services, TodayViewModel(app: app))
    }

    @Test func aSplitDayFromStartToStamp() async {
        let (app, services, model) = await open(.weekNine)
        #expect(model.changeRow != nil)
        app.changeRun(.split)
        #expect(model.kicker == "Part 1 of 2")
        await app.answer(.great)
        await app.sendToWatch()
        app.sheet = nil
        services.recordRun(minutes: 25, day: app.today)
        await app.refresh()
        #expect(app.sheet == nil && model.kicker == "Part 2 of 2" && model.mainAction == .sendToWatch && model.canReportRun && model.changeRow == nil)
        services.recordRun(minutes: 25, day: app.today)
        await app.refresh()
        #expect(app.sheet == .runFeedback)
        app.finishRun(finishedEveryPart: true, feeling: .good)
        #expect(model.isDone)
    }

    @Test func stretchingOnTheiPhoneSkipsTheWatchMoves() async {
        let (app, services, _) = await open(.freshMorning)
        #expect(services.snapshot?.run?.skipsMoves == nil)
        app.finishStretching()
        let run = services.snapshot!.run!
        let live = LiveRunViewModel(run: run, edges: nil)
        for second in 0..<300 { _ = live.update(elapsed: Double(second), rate: nil) }
        #expect(run.skipsMoves == true && live.move == nil)
    }

    @Test func treadmillBringsThePlannedRunBack() async {
        let (app, _, _) = await open(.weekNine)
        let page = ChangeRunViewModel(app: app)
        #expect(page.new.count == 3 && page.newNote == nil && page.gentler.count == 3)
        app.changeRun(.new(.hills))
        #expect(page.current == .new(.hills))
        app.setUsesTreadmill(true)
        #expect(page.current == nil && page.newNote != nil)
    }

    @Test func aStrengthDayOffersTheRoutine() async {
        let (app, _, model) = await open(.strengthDay)
        #expect(model.mainAction == .startStrength)
        app.finishStrength()
        #expect(model.isDone && !app.rewards.isEmpty)
    }

    /// Logs saved before these features must still open.
    @Test func oldLogsStillOpen() throws {
        var log = TrainingLog()
        log.changes = [today: .new(.play)]
        #expect(try JSONDecoder().decode(TrainingLog.self, from: JSONEncoder().encode(log)) == log)
        let old = #"{"name":"Easy run","style":"easy","warmup":5,"blocks":[],"cooldown":5}"#
        #expect(try JSONDecoder().decode(PlannedRun.self, from: Data(old.utf8)).change == nil)
    }
}
