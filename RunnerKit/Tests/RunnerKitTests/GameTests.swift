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
        #expect(s.lessonEarnsStamp(today: today))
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
        #expect(!s.lessonEarnsStamp(today: today) && s.chooseRun(today: today) == nil)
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
