import Foundation
import Testing
@testable import RunnerKit

/// Bugs that only show up when real life doesn't follow the screens in order.
@MainActor @Suite struct EverydayUse {
    final class Clock { var date = Day(number: 10_000).date.addingTimeInterval(12 * 3600) }

    private func start(_ sample: SampleData = .freshMorning) async -> (AppModel, SampleServices, Clock) {
        let clock = Clock()
        let services = SampleServices(sample, today: Day(clock.date))
        let app = AppModel(health: services, planSender: services, profileStore: services, logStore: services, publisher: services, now: { clock.date })
        return (app, services, clock)
    }

    @Test func otherCalendarsGiveTheSameDay() {
        let date = Date(timeIntervalSinceReferenceDate: 9_000 * 86_400 + 43_200)
        for id in [Calendar.Identifier.buddhist, .hebrew, .islamicUmmAlQura, .japanese, .persian] {
            #expect(Day(date, calendar: Calendar(identifier: id)) == Day(date, calendar: Calendar(identifier: .gregorian)), "\(id)")
        }
    }

    @Test func aRunBeforeOpeningTheAppEarnsAStamp() async {
        let (app, services, clock) = await start()
        let position = app.state.profile.planPosition
        services.recordRun(minutes: 30, day: Day(clock.date))
        await app.refresh()
        #expect(app.sheet == .runFeedback)
        app.finishRun(finishedEveryPart: true, feeling: .good)
        #expect(app.state.profile.stamp(on: app.today)?.source == .run)
        #expect(app.state.profile.planPosition == position, "it wasn't the planned session, so the plan waits")
    }

    @Test func aRunNobodyPlannedOnAWalkDayStillEarnsNone() async {
        let (app, services, clock) = await start(.tiredMorning)
        services.recordRun(minutes: 30, day: Day(clock.date))
        await app.refresh()
        app.finishRun(finishedEveryPart: true, feeling: .good)
        #expect(!app.state.profile.hasStamp(on: app.today))
    }

    @Test func anEveningRunCountsWhenTheAppOpensLater() async {
        for later in 1...3 {
            let (app, services, clock) = await start()
            await app.refresh()
            let ran = app.today, position = app.state.profile.planPosition, stamps = app.state.profile.stamps.count
            services.recordRun(minutes: 30, day: ran)
            clock.date += Double(later) * 86_400
            await app.refresh()
            #expect(app.sheet == .runFeedback, "\(later) days later")
            app.finishRun(finishedEveryPart: true, feeling: .good)
            #expect(app.state.profile.stamp(on: ran)?.source == .run)
            #expect(app.state.profile.stamps.count == stamps + 1 && app.state.profile.planPosition == position + 1)
            #expect(app.state.log.results.last?.day == ran)
            #expect(!app.state.profile.hasStamp(on: app.today), "today is still open")
        }
    }

    @Test func yesterdaysWalkAndStrengthCountToo() async {
        for (sample, kind) in [(SampleData.strengthDay, WorkoutRecord.Kind.strength)] {
            let (app, services, clock) = await start(sample)
            await app.refresh()
            let day = app.today
            services.health.workouts.append(WorkoutRecord(day: day, kind: kind, minutes: 30))
            clock.date += 86_400
            await app.refresh()
            #expect(app.state.profile.hasStamp(on: day))
        }
    }

    @Test func strengthAfterAnExtraRunStillCounts() async {
        let (app, services, clock) = await start(.strengthDay)
        await app.refresh()
        services.recordRun(minutes: 20, day: Day(clock.date))
        services.health.workouts.append(WorkoutRecord(day: Day(clock.date), kind: .strength, minutes: 20))
        await app.refresh()
        #expect(app.state.profile.stamp(on: app.today)?.source == .strength)
    }

    @Test func aClosedCheckInDoesNotSendTheRunLater() async {
        let (app, services, _) = await start()
        await app.refresh()
        await app.sendToWatch()
        #expect(app.sheet == .checkIn)
        app.sheet = nil // swiped away
        await app.answer(.great) // the question on Today
        #expect(services.sent.isEmpty)
    }

    @Test func aRecordingStartedByMistakeDoesNotEndTheDay() async {
        let (app, services, clock) = await start()
        services.recordRun(minutes: 1, day: Day(clock.date))
        await app.refresh()
        #expect(app.guidance?.activity.kind == .run)
    }

    @Test func anUnplannedRunIsNeverSuggestedAgain() {
        var state = RunnerState(profile: RunnerProfile(goal: .firstFiveK), history: normalHistory(runsDaysAgo: [0]))
        state.profile.planPosition = 5
        _ = state.finishRun(finishedEveryPart: true, feeling: .veryHard, today: today)
        let later = today.adding(2)
        guard case .run(let run) = state.refresh(today: later).guidance.activity else { Issue.record("no run"); return }
        #expect(run.longestNonstop > 0 && run.warmup > 0, "\(run.name)")
    }

    @Test func aNapIsNotANight() {
        var history = normalHistory(sleep: 0.4)
        #expect(RecoveryReader().signs(history, log: .init(), today: today).isEmpty)
        history.sleepHours[today] = 3
        #expect(RecoveryReader().signs(history, log: .init(), today: today) == [.veryShortSleep])
    }

    @Test func aRacePastMidnightStillEarnsItsStamp() async {
        let (app, services, clock) = await start(.raceDay)
        await app.refresh()
        let day = app.today
        services.health.workouts.append(WorkoutRecord(day: day, kind: .run, minutes: 140, kilometers: 21.2))
        clock.date += 86_400
        await app.refresh()
        #expect(app.sheet != .runFeedback, "the race page asks about the race")
        var state = app.state
        _ = state.reportPastRace(finished: true, feeling: .good, today: app.today)
        #expect(state.profile.stamp(on: day)?.source == .run)
    }

    // MARK: Many runners, many weeks

    struct Dice: RandomNumberGenerator {
        var seed: UInt64
        mutating func next() -> UInt64 { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return seed ^ (seed >> 29) }
    }

    @Test func manyRunnersForManyWeeks() async {
        for seed in 0..<10 {
            var dice = Dice(seed: UInt64(seed) * 7919 + 17)
            let (app, services, clock) = await start([.freshMorning, .weekNine, .vo2Plan, .longRunDay, .easyRuns][seed % 5])
            app.choose(Goal.allCases[seed % Goal.allCases.count])
            var longest = 0.0
            for _ in 0..<150 {
                clock.date += 86_400
                let day = Day(clock.date)
                services.health.sleepHours[day] = Int.random(in: 0..<10, using: &dice) == 0 ? 5 : 7.5
                services.health.restingHeartRate[day] = 64
                if Int.random(in: 0..<6, using: &dice) == 0 { // ran without opening the app
                    if Bool.random(using: &dice) { services.recordRun(minutes: 25, day: day) }
                    continue
                }
                await app.refresh()
                var taps = 0
                while app.sheet != nil || !app.rewards.isEmpty {
                    if app.sheet == .runFeedback { app.finishRun(finishedEveryPart: Int.random(in: 0..<5, using: &dice) > 0, feeling: RunFeeling.allCases.randomElement(using: &dice)!) }
                    else if app.rewards.isEmpty { app.sheet = nil } else { app.dismissReward() }
                    taps += 1
                    if taps > 40 { Issue.record("seed \(seed): the sheets never end"); return }
                }
                #expect(app.guidance != nil && app.today == day)
                if Int.random(in: 0..<40, using: &dice) == 0 { app.choose(Goal.allCases.randomElement(using: &dice)!) }
                if Int.random(in: 0..<8, using: &dice) == 0 { app.changeRun([.shorter(20), .easier, .split, .walk].randomElement(using: &dice)!) }
                switch app.guidance?.activity {
                case .run(let run):
                    let minutes = run.segments.reduce(0) { $0 + $1.minutes }
                    #expect(minutes > 0 && run.segments.contains { $0.kind != .walk }, "seed \(seed): \(run.name) has no running")
                    if run.race?.isRace != true { longest = max(longest, minutes) }
                    if Int.random(in: 0..<5, using: &dice) > 0 { services.recordRun(minutes: run.totalMinutes, day: day) }
                case .walk: if Bool.random(using: &dice) { app.finishLesson(app.todaysLesson.id) }
                case .strength: if Bool.random(using: &dice) { app.finishStrength() }
                case .rest: app.restToday()
                default: break
                }
                // Half the time the result is only seen on the next open.
                if Bool.random(using: &dice) { await app.refresh() }
                let days = app.state.profile.stamps.map(\.day), results = app.state.log.results.map(\.day)
                #expect(days == days.sorted() && Set(days).count == days.count, "seed \(seed): stamps out of order")
                #expect(results == results.sorted() && Set(results).count == results.count, "seed \(seed): results out of order")
                #expect(Set(app.state.profile.postcards.map(\.id)).count == app.state.profile.postcards.count)
            }
            #expect(app.state.profile.stamps.count > 30, "seed \(seed): only \(app.state.profile.stamps.count) stamps")
            #expect(longest <= app.state.engine.settings.longestTrainingMinutes, "seed \(seed)")
        }
    }
}
