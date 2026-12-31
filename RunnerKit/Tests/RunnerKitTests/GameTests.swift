import Foundation
import Testing
@testable import RunnerKit

private func state(_ history: HealthHistory = normalHistory(), edit: (inout RunnerState) -> Void = { _ in }) -> RunnerState {
    var state = RunnerState(profile: RunnerProfile(goal: .firstFiveK), history: history)
    edit(&state)
    return state
}

private func ranToday(_ history: inout HealthHistory, minutes: Double = 30, km: Double? = nil) {
    history.workouts.append(WorkoutRecord(day: today, kind: .run, minutes: minutes, kilometers: km))
}

@Suite struct Stamps {
    @Test func aSuggestedRunEarnsAStampAndMovesThePlan() {
        var s = state()
        _ = s.refresh(today: today)
        ranToday(&s.history)
        #expect(s.refresh(today: today).guidance.rule == .alreadyDone)
        #expect(s.runWaitingForFeedback(today: today) != nil)
        let rewards = s.finishRun(finishedEveryPart: true, feeling: .good, today: today)
        #expect(rewards.first == .stamp(filled: 1, source: .run))
        #expect(rewards.contains(.postcard(PostcardCatalog.milestones[0])))
        #expect(s.profile.planPosition == 1)
        #expect(s.finishRun(finishedEveryPart: true, feeling: .good, today: today).isEmpty)
        #expect(s.profile.stamps.count == 1)
    }
    @Test func stoppingEarlyStillEarnsTheStampButRepeatsTheSession() {
        var s = state()
        _ = s.refresh(today: today)
        ranToday(&s.history, minutes: 12)
        #expect(!s.finishRun(finishedEveryPart: false, feeling: .veryHard, today: today).isEmpty)
        #expect(s.profile.planPosition == 0 && s.record.longestNonstop() == 0)
    }
    @Test func runningOnARestDayEarnsNoStampButTheLessonDoes() {
        var s = state(normalHistory(runsDaysAgo: [1]))
        _ = s.refresh(today: today)
        #expect(s.chooseRun(today: today) != nil)
        ranToday(&s.history)
        _ = s.refresh(today: today)
        let rewards = s.finishRun(finishedEveryPart: true, feeling: .good, today: today)
        #expect(!rewards.contains { if case .stamp = $0 { true } else { false } })
        #expect(s.profile.planPosition == 0)
        #expect(!s.canRest(today: today) && s.lessonPrize(today: today) == .stamp)
        #expect(s.finishLesson("rest-day", today: today) == [.stamp(filled: 1, source: .lesson)])
    }
    @Test func aLessonOnARunDayIsSavedWithoutAStamp() {
        var s = state()
        _ = s.refresh(today: today)
        #expect(s.finishLesson("sleep", today: today).isEmpty)
        #expect(s.profile.lessonsRead == ["sleep"])
    }
    @Test func aWalkFromHealthEarnsTheWalkDay() {
        var s = state(normalHistory(runsDaysAgo: [1]))
        s.history.workouts.append(WorkoutRecord(day: today, kind: .walk, minutes: 22))
        #expect(s.refresh(today: today).rewards == [.stamp(filled: 1, source: .walk)])
        #expect(s.refresh(today: today).rewards.isEmpty)
    }
    @Test func fiveStampsMakeAPostcardAndMissedDaysTakeNothing() {
        var profile = RunnerProfile()
        for i in 0..<4 { _ = profile.addStamp(.lesson, on: today.adding(i * 9)) }
        #expect(profile.stampsOnCard == 4)
        #expect(profile.addStamp(.run, on: today.adding(100)) == [.stamp(filled: 5, source: .run), .postcard(PostcardCatalog.stampCards[0])])
        #expect(profile.stampsOnCard == 0 && profile.cardInProgress.name == "Palm Boulevard")
    }
    @Test func postcardsNeverRunOut() {
        for set in 0..<40 {
            let card = PostcardCatalog.stampCard(set: set)
            #expect(PostcardCatalog.postcard(id: card.id) == card)
        }
        #expect(Set((0..<40).map { PostcardCatalog.stampCard(set: $0).id }).count == 40)
        #expect(PostcardCatalog.milestones.allSatisfy { PostcardCatalog.postcard(id: $0.id) == $0 })
    }
    @Test func noGameInAnEmergency() {
        var s = state()
        s.answer(.emergency, today: today)
        _ = s.refresh(today: today)
        #expect(s.lessonPrize(today: today) == .none && s.chooseRun(today: today) == nil)
        #expect(s.log.needsDoctor)
    }
    @Test func laterAdviceCannotChangeAnEarnedDay() {
        var s = state()
        _ = s.refresh(today: today)
        ranToday(&s.history)
        _ = s.refresh(today: today)
        s.answer(.tiredOrSore, today: today)
        _ = s.refresh(today: today)
        #expect(s.log.entries[today]?.suggested == .run)
    }
}

@Suite struct Growing {
    /// A runner who does everything suggested, day after day.
    @Test func aWholeJourney() {
        var s = RunnerState(profile: RunnerProfile(goal: .firstFiveK))
        var stages: [Stage: Int] = [:], day = today, longestGap = 0, previousRun: Day?
        for index in 0..<200 {
            day = today.adding(index)
            let guidance = s.refresh(today: day).guidance
            stages[s.profile.stage, default: 0] += 1
            switch guidance.activity {
            case .run(let run):
                if let previousRun { longestGap = max(longestGap, day - previousRun) }
                previousRun = day
                s.history.workouts.append(WorkoutRecord(day: day, kind: .run, minutes: Double(run.totalMinutes), kilometers: Double(run.totalMinutes) / 7.5))
                _ = s.refresh(today: day)
                _ = s.finishRun(finishedEveryPart: true, feeling: .good, today: day)
            default:
                _ = s.finishLesson(LessonLibrary.pick(for: .rest, read: s.profile.lessonsRead).id, today: day)
            }
        }
        #expect(s.profile.stage == .build)
        #expect(s.profile.stamps.count == 200)
        #expect(longestGap <= 3)
        #expect((60...75).contains(stages[.runWalk]!), "run and walk took \(stages[.runWalk]!) days")
        #expect(s.profile.postcards.contains { $0.id == "first-5k" })
        #expect(s.showsNumbers)
    }
    @Test func numbersAppearAtThirtyMinutesAndCanBeHidden() {
        var s = state()
        #expect(!s.showsNumbers)
        s.log.results = [result(daysAgo: 2)]
        #expect(s.showsNumbers)
        s.profile.detail = .simple
        #expect(!s.showsNumbers)
    }
    @Test func lessonsRotate() {
        var read: [String] = []
        for _ in LessonLibrary.all.dropLast() { read.append(LessonLibrary.pick(for: .rest, read: read).id) }
        #expect(Set(read).count == LessonLibrary.all.count - 1)
        #expect(!read.contains("coming-back"))
        for lesson in LessonLibrary.all { #expect(lesson.question.answers.indices.contains(lesson.question.correct)) }
    }
    /// Links are identified by their address, so a repeated one would disappear from the list.
    @Test func lessonSourcesAreUniqueSecureLinks() {
        #expect(LessonLibrary.lesson(id: "breath-work")?.sources.isEmpty == false)
        for lesson in LessonLibrary.all {
            #expect(Set(lesson.sources.map(\.url)).count == lesson.sources.count)
            for source in lesson.sources { #expect(source.url.hasPrefix("https://") && !source.claim.isEmpty && !source.name.isEmpty) }
        }
    }
}

@Suite struct RestDays {
    /// Resting is enough on every kind of day, and the plan keeps its place.
    @Test func restEarnsAStampAndKeepsThePlan() {
        for history in [normalHistory(), normalHistory(runsDaysAgo: [1]), normalHistory(runsDaysAgo: [2, 4, 6]), normalHistory(sleep: 5, restingYesterday: 72)] {
            var s = RunnerState(profile: RunnerProfile(goal: .firstFiveK), history: history)
            s.profile.planPosition = 5
            _ = s.refresh(today: today)
            let run = s.engine.planner.next(s.profile, log: s.log, history: s.history, today: today)
            #expect(s.canRest(today: today))
            #expect(s.rest(today: today) == [.stamp(filled: 1, source: .rest)])
            #expect(s.rest(today: today).isEmpty && s.profile.stamps.count == 1, "one stamp a day")
            #expect(s.profile.planPosition == 5)
            #expect(s.engine.planner.next(s.profile, log: s.log, history: s.history, today: today.adding(1)) == run)
        }
    }
    @Test func aLessonTurnsTheStampGoldOnce() {
        var s = RunnerState(profile: RunnerProfile(goal: .firstFiveK), history: normalHistory())
        _ = s.refresh(today: today)
        _ = s.rest(today: today)
        #expect(s.lessonPrize(today: today) == .goldEdge)
        #expect(s.finishLesson("sleep", today: today) == [.goldEdge(filled: 1)])
        #expect(s.finishLesson("strength", today: today).isEmpty && s.profile.stamps.count == 1)
    }
    @Test func aLessonFirstOnARestDayEarnsBothAtOnce() {
        var s = RunnerState(profile: RunnerProfile(goal: .firstFiveK), history: normalHistory(runsDaysAgo: [1], sleep: 4, restingYesterday: 75))
        #expect(s.refresh(today: today).guidance.activity == .rest)
        #expect(s.finishLesson("rest-day", today: today) == [.stamp(filled: 1, source: .rest)])
        #expect(s.profile.newestStamps(1) == [Stamp(day: today, source: .rest, isGold: true)] && s.restDaysInARow(today: today) == 1)
    }
    @Test func goldKeepsItsPlaceOnTheCard() {
        var profile = RunnerProfile()
        profile.stamps = (0..<7).map { Stamp(day: today.adding($0), source: .rest, isGold: $0 == 1 || $0 == 6) }
        #expect(profile.newestStamps(2).map(\.isGold) == [false, true])
        profile.stamps.removeLast(2)
        #expect(profile.newestStamps(5).map(\.isGold) == [false, true, false, false, false])
    }
    @Test func noRestStampAfterARunOrInAnEmergency() {
        var ran = RunnerState(profile: RunnerProfile(goal: .firstFiveK), history: normalHistory(runsDaysAgo: [0]))
        _ = ran.refresh(today: today)
        #expect(ran.rest(today: today).isEmpty)
        var ill = RunnerState(profile: RunnerProfile(goal: .firstFiveK), history: normalHistory())
        ill.answer(.emergency, today: today)
        _ = ill.refresh(today: today)
        #expect(!ill.canRest(today: today))
    }
}

@MainActor @Suite struct RacePathScreens {
    private func start(_ sample: SampleData, _ goal: Goal) async -> AppModel {
        let app = SampleServices(sample).makeApp()
        app.choose(goal)
        app.tellAbout(AboutRunner(birthYear: 1990))
        app.finishScreening(needsDoctor: false)
        await app.chooseHealth(true)
        StartingPointViewModel(start: app.startingPoint!, app: app).begin(.suggested)
        return app
    }
    @Test func pickingAMarathonExplainsTheFirstStep() async {
        let app = await start(.experiencedRunner, .marathon)
        let plan = PlanViewModel(app: app)
        #expect(app.sheet == .racePath && plan.pathTitle == "First, the 10K plan")
        #expect(plan.pathExplanation[0].contains("still the marathon") && plan.steps.contains { $0.status == .now })
        #expect(TodayViewModel(app: app).kicker == "10K plan, toward your marathon")
        let beginner = await start(.firstDay, .marathon)
        #expect(beginner.sheet == .racePath && PlanViewModel(app: beginner).pathTitle == "First, build your base")
    }
    @Test func goalsThatStartDirectlySayNothing() async {
        let direct = await start(.experiencedRunner, .tenK)
        #expect(direct.sheet == nil && TodayViewModel(app: direct).kicker == "Good day to run")
        let fitter = await start(.firstDay, .getFitter)
        #expect(fitter.sheet == nil)
    }
}

@Suite struct RacePaths {
    /// Picking a marathon can start a shorter plan, so the app has to say why.
    @Test func aShorterPlanIsExplained() {
        var s = RunnerState(profile: RunnerProfile(goal: .marathon), history: normalHistory())
        #expect(GoalProgress(s, today: today).path?.contains("building your base now, then the 10K plan, then the half marathon plan, then the marathon plan") == true)
        (s.profile.stage, s.profile.racePlan, s.profile.raceWeekStarted) = (.build, .tenK, today)
        #expect(GoalProgress(s, today: today).path?.contains("the 10K plan now, then the half marathon plan, then the marathon plan") == true)
        s.profile.racePlan = .marathon
        #expect(GoalProgress(s, today: today).path == nil)
        s.profile.goal = .getFitter
        #expect(GoalProgress(s, today: today).path == nil)
    }
}

@Suite struct Support {
    private func state(_ results: [RunResult], history: HealthHistory = normalHistory(runsDaysAgo: [])) -> RunnerState {
        var s = RunnerState(profile: RunnerProfile(goal: .firstFiveK), history: history)
        s.log.results = results
        s.profile.planPosition = 8
        return s
    }
    private var tough: RunnerState { state([7, 5, 2].map { result(daysAgo: $0, feeling: .veryHard) }) }

    @Test func threeToughRunsBringItOnce() {
        var s = tough
        #expect(s.supportReason(today: today) == .toughRuns)
        s.log.supportAnswered = today
        #expect(s.supportReason(today: today.adding(1)) == nil)
        #expect(state([7, 5, 2].map { result(daysAgo: $0, feeling: $0 == 5 ? .good : .veryHard) }).supportReason(today: today) == nil)
    }
    @Test func aGapCountsOnlyAfterRunningWithTheApp() {
        #expect(state([result(daysAgo: 10)]).supportReason(today: today) == .longGap)
        #expect(state([result(daysAgo: 9)]).supportReason(today: today) == nil)
        #expect(state([], history: normalHistory(runsDaysAgo: [30])).supportReason(today: today) == nil)
    }
    @Test func illnessPainAndRacesExplainAGap() {
        var ill = state([result(daysAgo: 12)])
        ill.log.checkIns[today.adding(-4)] = .illness
        #expect(ill.supportReason(today: today) == nil)
        var race = RunPlanner.easy(200)
        race.race = RaceStep(plan: .marathon, week: 0, kilometers: 42.2, isLong: true, isFull: true, isRace: true)
        #expect(state([result(daysAgo: 14, race)]).supportReason(today: today) == nil)
    }
    @Test func aPlateauNeedsSteadyRunning() {
        let flat = (0..<16).map { result(daysAgo: 50 - $0 * 3) }
        #expect(state(flat).supportReason(today: today) == .plateau)
        #expect(state(flat.dropLast() + [result(daysAgo: 2, RunPlanner.easy(33))]).supportReason(today: today) == nil)
    }
    @Test func anEasierWeekIsGentlerAndKeepsThePlan() {
        var s = tough
        s.startEasierWeek(today: today)
        let answer = s.refresh(today: today).guidance
        #expect(answer.rule == .easierWeek && answer.activity == .run(RunPlanner.runWalkPlan[5]))
        #expect(s.supportReason(today: today) == nil)
        s.history.workouts.append(WorkoutRecord(day: today, kind: .run, minutes: 30))
        #expect(s.finishRun(finishedEveryPart: true, feeling: .good, today: today).contains(.stamp(filled: 1, source: .run)))
        #expect(s.profile.planPosition == 8)
        #expect(s.isEasierWeek(today: today.adding(6)) && !s.isEasierWeek(today: today.adding(7)))
    }
    @Test func aWarningSignStillWinsInAnEasierWeek() {
        var s = tough
        s.startEasierWeek(today: today)
        s.answer(.pain, today: today)
        #expect(s.refresh(today: today).guidance.activity == .rest)
    }
    @Test func aRaceWeekStartsAgainAfterwards() {
        var s = tough
        (s.profile.stage, s.profile.racePlan, s.profile.raceWeek, s.profile.raceWeekStarted) = (.build, .tenK, 2, today.adding(-3))
        s.startEasierWeek(today: today)
        #expect(s.profile.raceWeek == 2 && s.profile.raceWeekStarted == today.adding(7))
    }
}

@MainActor @Suite struct SupportScreens {
    @Test func theMessageCanBeAnsweredEitherWay() async {
        for opens in [true, false] {
            let app = SampleServices(.toughWeek).makeApp()
            await app.refresh()
            let page = TodayViewModel(app: app)
            #expect(page.supportMessage?.contains("tough") == true)
            if opens { app.openSupport() } else { app.dismissSupport() }
            #expect(page.supportMessage == nil && (app.sheet == .support) == opens)
            app.startEasierWeek()
            #expect(app.guidance?.rule == .easierWeek)
        }
    }
    @Test func anEmergencyHidesIt() async {
        let app = SampleServices(.toughWeek).makeApp()
        await app.refresh()
        await app.answer(.emergency)
        #expect(TodayViewModel(app: app).supportMessage == nil)
    }
    @Test func everyTopicHasWordsAndHardTimesLeadToPeople() async {
        for sample in [SampleData.toughWeek, .firstDay] {
            let app = SampleServices(sample).makeApp()
            await app.refresh()
            let model = SupportViewModel(app: app)
            for topic in SupportViewModel.Topic.allCases { #expect(!model.title(for: topic).isEmpty && model.paragraphs(for: topic).count == 2) }
            #expect(!model.offersEasierWeek(for: .hardTime))
        }
    }
}

@Suite struct Refueling {
    @Test func tipsFollowTheLengthOfTheRun() {
        #expect((1...8).map { RefuelTip.after(minutes: 30, runsSoFar: $0) } == RefuelTip.short + RefuelTip.short)
        #expect(RefuelTip.short.contains(.after(minutes: 60, runsSoFar: 3)))
        #expect(RefuelTip.after(minutes: 61, runsSoFar: 3) == .longer && RefuelTip.after(minutes: 121, runsSoFar: 3) == .long)
    }
    @Test func theWatchDecidesTheLength() {
        var s = RunnerState(profile: RunnerProfile(goal: .firstFiveK), history: normalHistory())
        _ = s.refresh(today: today)
        #expect(s.refuelTip(today: today) == nil)
        s.history.workouts.append(WorkoutRecord(day: today, kind: .run, minutes: 130))
        _ = s.finishRun(finishedEveryPart: true, feeling: .good, today: today)
        #expect(s.refuelTip(today: today) == .long)
        #expect(s.refuelTip(today: today.adding(1)) == nil)
    }
    @Test func onlyRunsOverAnHourNeedFoodAlongTheWay() {
        #expect(FuelGuide(minutes: 60).during.count == 1 && FuelGuide(minutes: 61).during[0].contains("about 30 grams"))
        #expect(FuelGuide(minutes: 121).during[0].contains("30 to 60 grams"))
        #expect(FuelGuide(minutes: 150, isRace: true).before[0].contains("already tried"))
        #expect(!FuelGuide(minutes: 150).before[0].contains("already tried"))
    }
    /// Counting can harm people with a history of disordered eating.
    @Test func foodAdviceNeverCountsCaloriesOrWeight() {
        var words: [String] = (RefuelTip.short + [.longer, .long]).map { $0.title + $0.text }
        for minutes in [30.0, 90, 150] {
            let guide = FuelGuide(minutes: minutes, isRace: minutes > 100)
            words += [guide.line, guide.after] + guide.before + guide.during
        }
        for id in ["refuel", "eating-enough"] { words += LessonLibrary.lesson(id: id)?.paragraphs ?? [] }
        for text in words { #expect(!["calorie", "weight", "burn", "diet "].contains { text.lowercased().contains($0) }, "\(text)") }
    }
}

@MainActor @Suite struct FuelScreens {
    @Test func aLongRunDayExplainsFuelUntilItIsDone() async {
        let services = SampleServices(.longRunDay), app = services.makeApp()
        await app.refresh()
        let page = TodayViewModel(app: app)
        guard case .run(let run) = app.guidance?.activity else { Issue.record("expected a run"); return }
        #expect(run.race?.isLong == true && run.totalMinutes > 60)
        #expect(page.fuel == FuelGuide(minutes: Double(run.totalMinutes)) && page.longRunNote == nil)
        app.restToday()
        #expect(page.fuel == nil && page.longRunNote != nil, "the long run is still next")
        await app.answer(.pain)
        #expect(page.longRunNote == nil)
    }
    @Test func beginnersAreNotToldToPrepare() async {
        let app = SampleServices(.tiredMorning).makeApp()
        await app.refresh()
        #expect(TodayViewModel(app: app).longRunNote == nil)
    }
}

@MainActor @Suite struct RestScreens {
    @Test func theRefuelTipStaysAfterTheRunIsDone() async {
        let services = SampleServices(.freshMorning), app = services.makeApp()
        await app.refresh()
        let page = TodayViewModel(app: app)
        #expect(page.refuelTip == nil)
        services.recordRun(minutes: 30)
        await app.refresh()
        app.finishRun(finishedEveryPart: true, feeling: .good)
        #expect(page.refuelTip != nil && page.showsDone)
        await app.answer(.emergency)
        #expect(page.refuelTip == nil)
    }
    @Test func askingForRestOnARunDay() async {
        let services = SampleServices(.freshMorning), app = services.makeApp()
        await app.refresh()
        let page = TodayViewModel(app: app)
        #expect(page.mainAction == .sendToWatch && page.canAskForRest && !page.offersGoldLesson)
        app.restToday()
        #expect(app.rewards.first == .stamp(filled: page.stampsFilled, source: .rest))
        #expect(page.isResting && page.doneText.contains("listening to your body") && page.offersGoldLesson)
        #expect(!page.canAskForRest && !page.canReportRun && page.plan.isEmpty && !page.asksAboutRest)
        #expect(services.snapshot?.title == "Resting today" && services.snapshot?.run == nil)
        app.finishLesson("sleep")
        #expect(!page.offersGoldLesson && page.stamps.last?.source == .rest && page.stamps.last?.isGold == true)
    }
    @Test func anEmergencyAfterRestingIsNotHidden() async {
        let services = SampleServices(.freshMorning), app = services.makeApp()
        await app.refresh()
        app.restToday()
        await app.answer(.emergency)
        let page = TodayViewModel(app: app)
        #expect(page.title == "Stop and get medical help" && !page.isResting && !page.showsDone && !page.offersGoldLesson)
        #expect(services.snapshot?.title == "Your plan is paused")
    }
    @Test func threeRestDaysInARowBringAGentleQuestion() async {
        let services = SampleServices(.freshMorning)
        services.log.restDays = [1, 2].map { Day(Date()).adding(-$0) }
        let app = services.makeApp()
        await app.refresh()
        app.restToday()
        #expect(TodayViewModel(app: app).asksAboutRest)
    }
}

@Suite struct Trends {
    private func readings(_ early: Double, _ late: Double) -> [Reading] {
        [70, 65, 60, 55].map { Reading(day: today.adding(-$0), value: early + Double($0 % 2)) }
            + [20, 14, 8, 2].map { Reading(day: today.adding(-$0), value: late) }
    }
    @Test func saysImprovingOnlyForARealChange() {
        #expect(FitnessTrend(readings: [], today: today) == .noReadings)
        #expect(FitnessTrend(readings: Array(readings(30, 40).suffix(4)), today: today) == .tooEarly(latest: 40))
        guard case .steady = FitnessTrend(readings: readings(30, 31), today: today) else { Issue.record("expected steady"); return }
        guard case .improving = FitnessTrend(readings: readings(30, 34), today: today) else { Issue.record("expected improving"); return }
    }
    @Test func daysIgnoreClockChanges() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Chicago")!
        let days = (0..<400).map { offset in
            Day(calendar.date(byAdding: .day, value: offset, to: calendar.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 23, minute: 30))!)!, calendar: calendar).number
        }
        #expect(zip(days, days.dropFirst()).allSatisfy { $1 - $0 == 1 })
    }
}

@MainActor @Suite struct Collection {
    private func model(_ edit: (inout RunnerProfile) -> Void) -> PostcardsViewModel {
        let services = SampleServices(.freshMorning, today: Day(Date()))
        services.profile.stamps = []
        services.profile.postcards = []
        edit(&services.profile)
        return PostcardsViewModel(app: services.makeApp())
    }

    @Test func aStampCardRemembersItsFiveStamps() {
        let end = Day(Date())
        let page = model { p in for ago in stride(from: 24, through: 0, by: -4) { _ = p.addStamp(.run, on: end.adding(-ago)) } }
        #expect(page.earned.count == 1 && page.earned[0].stamps.map(\.day) == [24, 20, 16, 12, 8].map { end.adding(-$0) })
        #expect(page.upcoming[0].name == "Palm Boulevard" && page.upcoming[0].how == "2 of 5 stamps")
        #expect(page.story(of: page.earned[0].stamps[1]).contains("Stamp 2 of 5 for Sunset Pier"))
    }
    @Test func aFirstHasNoStampsOnItsBack() {
        let page = model { _ = $0.addPostcard(PostcardCatalog.milestones[0], on: Day(Date())) }
        #expect(page.earned[0].stamps.isEmpty && page.earned[0].backLine == "Finish your first run")
    }
    @Test func theCalendarHasTheRightDays() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        func day(_ y: Int, _ m: Int, _ d: Int) -> Day { Day(calendar.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!, calendar: calendar) }
        let stamp = DatedStamp(stamp: Stamp(day: day(2026, 12, 31), source: .run))
        let january = StampMonth(monthsBack: 0, from: day(2027, 1, 20), stamps: [stamp])
        // January 1, 2027 is a Friday.
        #expect(january.days.count == 31 && january.stamps.isEmpty && january.leadingBlanks(firstWeekday: 1) == 5 && january.leadingBlanks(firstWeekday: 2) == 4)
        let december = StampMonth(monthsBack: 1, from: day(2027, 1, 31), stamps: [stamp])
        #expect(december.first == day(2026, 12, 1) && december.stamps.count == 1 && december.number(of: stamp.day) == 31)
        #expect(StampMonth(monthsBack: 11, from: day(2029, 1, 31), stamps: []).days.count == 29)
        #expect(day(2027, 1, 12).longText.contains("12") && day(2027, 1, 1).monthText.contains("2027"))
    }
    @Test func theCalendarStopsAtTheFirstStampAndToday() {
        let page = model { _ = $0.addStamp(.run, on: Day(Date()).adding(-40)) }
        #expect(!page.canGoForward && page.canGoBack)
        while page.canGoBack { page.goBack() }
        #expect(page.month.stamps.count == 1 && page.monthSummary == "1 stamp, 0 postcards" && page.canGoForward)
        #expect(!model { _ in }.canGoBack)
    }
    @Test func restingLearningAndComingBackEarnPostcards() {
        var s = state { $0.profile.stamps = (1...4).map { Stamp(day: today.adding(-10 * $0), source: .rest) }.reversed() }
        _ = s.refresh(today: today)
        #expect(s.rest(today: today).contains(.postcard(PostcardCatalog.postcard(id: "care-rest")!)))
        var learner = state { $0.profile.lessonsRead = ["refuel"] }
        _ = learner.refresh(today: today)
        #expect(learner.finishLesson("eating-enough", today: today) == [.postcard(PostcardCatalog.postcard(id: "care-food")!)])
        #expect(learner.finishLesson("eating-enough", today: today).isEmpty)
        for (days, isBack) in [(9, false), (10, true)] {
            var s = state(normalHistory(runsDaysAgo: [days]))
            _ = s.refresh(today: today)
            ranToday(&s.history)
            #expect(s.finishRun(finishedEveryPart: true, feeling: .good, today: today).contains(.postcard(PostcardCatalog.postcard(id: "care-comeback")!)) == isBack)
        }
    }
    @Test func aFirstRunIsNotAComebackAndEmergenciesPauseTheGame() {
        var s = state(normalHistory(runsDaysAgo: []))
        _ = s.refresh(today: today)
        ranToday(&s.history)
        #expect(!s.finishRun(finishedEveryPart: true, feeling: .good, today: today).contains(.postcard(PostcardCatalog.postcard(id: "care-comeback")!)))
        var ill = state { $0.profile.lessonsRead = ["refuel"] }
        ill.answer(.emergency, today: today)
        _ = ill.refresh(today: today)
        #expect(ill.finishLesson("eating-enough", today: today).isEmpty && ill.refresh(today: today).rewards.isEmpty)
    }
    @Test func theSampleCollectionHasEveryKindOfStamp() {
        let page = PostcardsViewModel(app: SampleServices(.collector).makeApp())
        #expect(page.earned.contains { $0.id == "care-every-kind" } && page.earned.contains { $0.stamps.count == 5 })
    }
}

@MainActor @Suite struct GreetingAndScore {
    @Test func theGreetingFollowsTheClock() {
        #expect((0..<24).map { TimeOfDay(hour: $0) } == Array(repeating: .night, count: 5) + Array(repeating: .sunrise, count: 7)
            + Array(repeating: .day, count: 5) + Array(repeating: .sunset, count: 3) + Array(repeating: .night, count: 4))
        #expect(TimeOfDay(hour: 11).greeting == "Good morning" && TimeOfDay(hour: 12).greeting == "Good afternoon" && TimeOfDay(hour: 17).greeting == "Good evening")
    }
    @Test func noGreetingAboveAWarning() async {
        let app = SampleServices(.freshMorning).makeApp()
        await app.refresh()
        #expect(TodayViewModel(app: app).greeting(.day) == "Good afternoon")
        await app.answer(.emergency)
        #expect(TodayViewModel(app: app).greeting(.day) == nil)
    }
    @Test func theScoreComparesRunnersOnlyWithThemselves() async {
        let services = SampleServices(.freshMorning), now = Day(Date())
        var app = services.makeApp()
        await app.refresh()
        #expect(!VO2MaxViewModel(app: app).hasScore && VO2MaxViewModel(app: app).readings.isEmpty)
        services.health.vo2Max = [70, 65, 60, 55, 20, 14, 8, 2, 2].enumerated().map { Reading(day: now.adding(-$1), value: $0 < 4 ? 30 : 34) }
        app = services.makeApp()
        await app.refresh()
        let page = VO2MaxViewModel(app: app)
        #expect(page.score == "34" && page.isImproving && page.status == "Up 4 since you started" && page.readings.count == 8)
        #expect(page.line.map(\.value) == [30, 30, 30, 30, 34, 34, 34, 34] && page.chartRange.contains(30) && page.chartRange.contains(34))
    }
}

@MainActor @Suite struct BuildingVO2Max {
    @Test func theHardDayExplainsItself() async {
        let app = SampleServices(.vo2Plan).makeApp()
        await app.refresh()
        let view = TodayViewModel(app: app), page = VO2MaxViewModel(app: app)
        #expect(view.kicker == "VO2 max plan, week 6 of 12" && view.title == "Strong repeats for 41 minutes", "\(view.kicker) \(view.title)")
        #expect(view.planSteps == ["Warm up with a 5 minute walk", "Run 5 min", "3 times: faster 3 min, walk 3 min", "Faster 3 min", "Cool down with a 10 minute walk"], "\(view.planSteps)")
        #expect(page.weeks.first(where: \.isNow)?.id == 6 && page.weeks.filter(\.isDone).count == 5)
        #expect(page.isImproving && page.isMyGoal && page.lessons.count == 4 && page.minutesThisWeek != nil)
        #expect(PlanViewModel(app: app).weeks == page.weeks)
    }
    @Test func beginnersAreToldTheyAreAlreadyBuildingIt() async {
        let app = SampleServices(.freshMorning).makeApp()
        await app.refresh()
        let page = VO2MaxViewModel(app: app)
        #expect(page.now.contains("already") && !page.isMyGoal && !page.weeks.contains { $0.isNow || $0.isDone })
        app.choose(.getFitter)
        #expect(page.isMyGoal && TodayViewModel(app: app).kicker == "Building your VO2 max")
    }
}

/// A design rule: motivate with how running feels, never with how long people live.
@MainActor @Suite struct NoTalkOfLifespan {
    @Test func nothingMentionsIt() async {
        let app = SampleServices(.vo2Plan).makeApp()
        await app.refresh()
        var words = VO2MaxViewModel.whyItMatters + VO2MaxViewModel.howToBuild + [VO2MaxViewModel.whyHonesty, VO2MaxViewModel.accuracy] + HeartZonesViewModel.honesty
        words += LessonLibrary.all.flatMap { $0.paragraphs + [$0.title, $0.summary, $0.question.prompt, $0.question.ifRight, $0.question.ifWrong] }
        words += (Source.vo2Max + Source.zones + Source.all).map(\.claim)
        for goal in Goal.allCases {
            app.choose(goal)
            words += [PlanViewModel(app: app).overview, goal.summary] + PlanViewModel(app: app).personal
        }
        for text in words { #expect(!["live longer", "living longer", "long life", "lifespan", "death", "adds years"].contains { text.lowercased().contains($0) }, "\(text)") }
    }
}
