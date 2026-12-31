import Foundation
import Testing
@testable import RunnerKit

/// A runner with regular 6 km runs and one of 17 km, ready for a half marathon.
private func readyState(_ distance: Goal = .halfMarathon, in days: Int, goal: Goal = .halfMarathon, longest: Double = 17, stage: Stage = .build) -> RunnerState {
    var profile = RunnerProfile(goal: goal)
    (profile.stage, profile.stageStarted) = (stage, today.adding(-60))
    profile.race = Race(name: "River Run", distance: distance, day: today.adding(days))
    var history = normalHistory(runsDaysAgo: [])
    history.workouts = (0..<12).map { index in
        let km = index == 3 ? longest : 6.0
        return WorkoutRecord(day: today.adding(-3 - index * 3), kind: .run, minutes: km * 7, kilometers: km)
    }
    return RunnerState(profile: profile, history: history)
}

@Suite struct RaceDayRules {
    @Test(arguments: Race.distances) func raceDaySuggestsTheRace(distance: Goal) {
        var state = readyState(distance, in: 0, longest: 26)
        let guidance = state.refresh(today: today).guidance
        guard case .run(let run) = guidance.activity else { Issue.record("expected the race"); return }
        #expect(guidance.rule == .raceDay && run.isRealRace && run.race?.kilometers == distance.kilometers)
        #expect(Wording.snapshot(guidance, state: state, today: today).title == "Race day")
    }

    @Test func safetyComesBeforeTheRace() {
        for (checkIn, kind) in [(CheckIn.emergency, Activity.Kind.getHelp), (.illness, .rest), (.pain, .rest), (.headCold, .walk)] {
            var state = readyState(in: 0)
            state.answer(checkIn, today: today)
            #expect(state.refresh(today: today).guidance.activity.kind == kind, "\(checkIn)")
        }
        var unready = readyState(.marathon, in: 0)
        #expect(unready.refresh(today: today).guidance.rule != .raceDay)
        // Too soon after a marathon.
        var recovering = readyState(in: 0)
        recovering.history.workouts.append(WorkoutRecord(day: today.adding(-6), kind: .run, minutes: 300, kilometers: 42.3))
        #expect(recovering.refresh(today: today).guidance.rule == .afterMarathon)
    }

    @Test func aBadNightAddsACautionAndKeepsTheRace() {
        var state = readyState(in: 0)
        state.history.sleepHours[today] = 3.5
        let guidance = state.refresh(today: today).guidance
        #expect(guidance.rule == .raceDay && guidance.reason.contains("okay to skip"))
        // Five days of signs is more than nerves.
        for ago in 1..<5 { state.log.entries[today.adding(-ago)] = DayEntry(suggested: .rest, heldBackBySigns: true) }
        #expect(state.refresh(today: today).guidance.rule != .raceDay)
    }

    /// The last weeks never hold a run longer than the plan's own easing-off weeks.
    @Test(arguments: Race.distances, [Goal.halfMarathon, .marathon, .getFitter, .runFarther]) func theLastWeeksAreLighter(distance: Goal, goal: Goal) {
        for days in 1...21 {
            var state = readyState(distance, in: days, goal: goal, longest: 26)
            let guidance = state.refresh(today: today).guidance
            if days == 1 { #expect(guidance.activity.kind == .rest && guidance.rule == .raceTomorrow) }
            guard case .run(let run) = guidance.activity else { continue }
            let coach = state.engine.planner.coach(state.profile, log: state.log, history: state.history, today: today)
            if let limit = coach.easingLimit(for: state.profile.race!) {
                #expect(Double(run.totalMinutes) <= max(20, limit * coach.pace), "\(distance) \(goal) \(days)")
                if days < 7 { #expect(!run.style.isHard) }
            }
        }
    }

    @Test func easingNeverTurnsAWalkBreakSessionIntoAStraightRun() {
        var state = RunnerState(profile: RunnerProfile(goal: .firstFiveK), history: normalHistory())
        state.profile.race = Race(name: "", distance: .firstFiveK, day: today.adding(2))
        guard case .run(let run) = state.refresh(today: today).guidance.activity else { Issue.record("expected a run"); return }
        #expect(run.hasWalkBreaks)
    }

    /// Follows the plan to a race date that comes weeks after the plan ends, or before it.
    @Test(arguments: [28, 84, 140]) func thePlanMeetsTheRaceDate(days: Int) {
        var state = readyState(in: days, longest: 11)
        for index in 0...days {
            let day = today.adding(index)
            let guidance = state.refresh(today: day).guidance
            guard case .run(let run) = guidance.activity else { continue }
            if index < days { #expect(run.race?.isRace != true, "a race on day \(index) of \(days)") }
            if index == days, run.race?.isRace != true { break }
            state.history.workouts.append(WorkoutRecord(day: day, kind: .run, minutes: Double(run.totalMinutes), kilometers: Double(run.totalMinutes) / 7))
            _ = state.refresh(today: day)
            _ = state.finishRun(finishedEveryPart: true, feeling: .good, today: day)
        }
        let raced = state.profile.postcards.contains { $0.id == "race-half" }
        #expect(raced == (days >= 84), "\(days)")
        if raced { #expect(state.profile.race == nil && state.profile.raceWeek == RacePlan.plan(for: .halfMarathon)!.weeks.count) }
    }

    @Test func readinessIsHonest() {
        func readiness(_ state: RunnerState) -> RaceReadiness {
            state.engine.planner.coach(state.profile, log: state.log, history: state.history, today: today).readiness(for: state.profile.race!)
        }
        #expect(readiness(readyState(in: 5)) == .ready)
        #expect(readiness(readyState(in: 100, longest: 11)) == .onTrack(spareWeeks: 2))
        #expect(readiness(readyState(in: 30, longest: 11)) == .tooSoon(weeksNeeded: 12))
        var new = RunnerState(profile: RunnerProfile(goal: .marathon))
        new.profile.race = Race(name: "", distance: .marathon, day: today.adding(60))
        guard case .tooSoon(let weeks) = readiness(new) else { Issue.record("too soon expected"); return }
        #expect((45...70).contains(weeks), "\(weeks)")
        new.profile.race = Race(name: "", distance: .firstFiveK, day: today.adding(28))
        #expect(readiness(new) == .onTrack(spareWeeks: 1))
    }
}

@Suite struct RaceFinish {
    @Test func finishingEarnsThePostcardWithTheRaceName() {
        var state = readyState(in: 0)
        _ = state.refresh(today: today)
        let rewards = state.finishRun(finishedEveryPart: true, feeling: .good, today: today)
        let cards = rewards.compactMap { if case .postcard(let card) = $0 { card } else { nil } }
        let card = cards.first { $0.isRace }
        #expect(card?.name == "River Run" && card?.banner?.contains(today.dateText) == true)
        #expect(cards.contains { $0.id == "first-half" } && !cards.contains { $0.id == "nonstop-30" }, "walks are allowed, so no nonstop card")
        #expect(state.profile.hasStamp(on: today) && state.profile.race == nil)
        #expect(state.profile.postcards.first { $0.id == "race-half" }?.title == "River Run")
        #expect(state.refresh(today: today).guidance.activity == .done)
        // A second half marathon keeps the first card.
        state.profile.race = Race(name: "Other", distance: .halfMarathon, day: today.adding(60))
        #expect(state.profile.postcards.filter { $0.id == "race-half" }.count == 1)
    }

    @Test func stoppingEarlyEarnsTheStampOnly() {
        var state = readyState(in: 0)
        _ = state.refresh(today: today)
        _ = state.finishRun(finishedEveryPart: false, feeling: .veryHard, today: today)
        #expect(!state.profile.postcards.contains { $0.id.hasPrefix("race-") } && state.profile.hasStamp(on: today) && state.profile.race == nil)
    }

    /// The runner decides. Finishing counts even when the app thought it was too soon.
    @Test func finishingAnUnplannedRaceStillCounts() {
        var state = readyState(.marathon, in: 0)
        _ = state.refresh(today: today)
        #expect(state.finishRun(finishedEveryPart: true, feeling: .veryHard, today: today).contains { if case .postcard(let card) = $0 { card.id == "race-marathon" } else { false } })
        let tomorrow = today.adding(1)
        #expect(state.refresh(today: tomorrow).guidance.rule == .afterMarathon)
    }

    @Test func aWarmUpJogIsNotTheRace() {
        var state = readyState(in: 0)
        state.history.workouts.append(WorkoutRecord(day: today, kind: .run, minutes: 12, kilometers: 1.6))
        #expect(state.runWaitingForFeedback(today: today) == nil && state.refresh(today: today).guidance.rule == .raceDay)
        state.history.workouts.append(WorkoutRecord(day: today, kind: .run, minutes: 150, kilometers: 21.2))
        #expect(state.runWaitingForFeedback(today: today)?.minutes == 150)
    }

    @Test func aRaceCanBeReportedLaterAndIsForgottenAfterAWeek() {
        var state = readyState(.marathon, in: -2, longest: 26)
        #expect(!state.reportPastRace(finished: true, feeling: .good, today: today).isEmpty)
        #expect(state.profile.postcards.first { $0.id == "race-marathon" }?.day == today.adding(-2))
        #expect(state.refresh(today: today).guidance.rule == .afterMarathon)
        var skipped = readyState(in: -2)
        #expect(skipped.reportPastRace(finished: false, feeling: .good, today: today).isEmpty && skipped.profile.race == nil)
        var old = readyState(in: -8)
        _ = old.refresh(today: today)
        #expect(old.profile.race == nil)
    }

    @Test func pacingAddsUpAndStartsSlower() {
        for distance in Race.distances {
            let plan = PacePlan(distance: distance, usualPace: 7)
            #expect(plan.parts.first?.from == 0 && abs((plan.parts.last?.to ?? 0) - distance.kilometers!) < 0.001)
            #expect(plan.parts[0].pace!.lowerBound > 7)
            #expect(Double(plan.finish!.lowerBound) <= distance.kilometers! * 7 && Double(plan.finish!.upperBound) >= distance.kilometers! * 7)
            #expect(PacePlan(distance: distance, usualPace: nil).finish == nil)
        }
        #expect(PacePlan(distance: .marathon, usualPace: 7).parts[2].pace!.lowerBound >= 7, "nobody is told to speed up late in a marathon")
    }

    @Test func aRaceSurvivesSaving() throws {
        var profile = RunnerProfile(goal: .tenK)
        profile.race = Race(name: "  ", distance: .tenK, day: today, packed: ["bib"])
        let copy = try JSONDecoder().decode(RunnerProfile.self, from: JSONEncoder().encode(profile))
        #expect(copy == profile && copy.race?.name == "My 10K")
    }
}

@MainActor @Suite struct RacePage {
    @Test func thePageFollowsTheCountdown() async {
        let app = SampleServices(.longRunDay).makeApp()
        await app.refresh()
        let page = RaceViewModel(app: app)
        #expect(page.todayLine == nil)
        app.saveRace(name: "River Run", distance: .halfMarathon, day: app.today.adding(20))
        #expect(page.countdown == "20 days to go" && !page.isClose && page.paceRows.allSatisfy { $0.pace != nil })
        app.togglePacked("bib")
        app.saveRace(name: "River Run", distance: .halfMarathon, day: app.today.adding(1))
        #expect(page.countdown == "Tomorrow" && page.isClose && page.packedCount == 1)
        app.togglePacked("bib")
        #expect(page.packedCount == 0)
        app.saveRace(name: "Past", distance: .tenK, day: app.today.adding(-1))
        #expect(page.race?.name == "River Run")
        app.removeRace()
        #expect(page.race == nil && page.todayLine == nil)
    }

    @Test func finishingShowsTheRaceNameInTheCollection() async {
        let app = SampleServices(.raceDay).makeApp()
        await app.refresh()
        #expect(TodayViewModel(app: app).title == "Race day")
        app.finishRun(finishedEveryPart: true, feeling: .good)
        let card = PostcardsViewModel(app: app).earned.first { $0.card.isRace }
        #expect(card?.card.name == "River City Half" && card?.stamps.isEmpty == true)
        #expect(!TodayViewModel(app: app).planSteps.contains { $0.contains("0 minute") })
    }
}
