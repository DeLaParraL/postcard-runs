import Foundation
import Testing
@testable import RunnerKit

@MainActor @Suite struct Treadmill {
    private let today = Day(Date())

    @Test func theChoiceIsRememberedAndSent() async {
        let services = SampleServices(.freshMorning), app = services.makeApp()
        await app.refresh()
        #expect(!app.usesTreadmill && services.snapshot?.onTreadmill == nil)
        app.setUsesTreadmill(true)
        #expect(services.log.usesTreadmill == true && services.snapshot?.onTreadmill == true)
        await app.answer(.great)
        await app.sendToWatch()
        #expect(services.sent.count == 1 && services.sentToTreadmill)
        app.setUsesTreadmill(false)
        #expect(services.snapshot?.onTreadmill == nil)
    }

    @Test func filesFromBeforeTheChoiceStillOpen() throws {
        let log = try JSONDecoder().decode(TrainingLog.self, from: JSONEncoder().encode(TrainingLog()))
        #expect(log.usesTreadmill == nil && !log.onTreadmill(RunPlanner.runWalkPlan[0]))
    }

    @Test func aTreadmillRunGetsItsOwnPostcardWithoutRoutes() async throws {
        let services = SampleServices(.freshMorning), app = services.makeApp()
        await app.refresh()
        app.setUsesTreadmill(true)
        services.recordRun(minutes: 30)
        await app.refresh()
        let routes = RoutePostcardsViewModel(app: app)
        await routes.load()
        #expect(!routes.isOn && routes.runs.count == 1)
        let run = try #require(routes.run(on: today))
        #expect(run.art == nil && run.title.hasPrefix("My treadmill run"))
        #expect(PostcardShareModel(run: run).picture == .run(nil, day: today))
        let recap = RecapViewModel(day: today, app: app)
        #expect(recap.subtitle.contains("On a treadmill") && recap.note != nil)
    }

    @Test func thenAndNowNeverMixesTreadmillAndOutdoors() {
        func history(earlyIndoor: Bool, lateIndoor: Bool) -> HealthHistory {
            var history = HealthHistory()
            for ago in [100, 97, 94, 91] { history.workouts.append(WorkoutRecord(day: today.adding(-ago), kind: .run, minutes: 30, kilometers: 4, averageHeartRate: 160, isIndoor: earlyIndoor)) }
            for ago in [10, 7, 4, 1] { history.workouts.append(WorkoutRecord(day: today.adding(-ago), kind: .run, minutes: 30, kilometers: 4, averageHeartRate: 145, isIndoor: lateIndoor)) }
            return history
        }
        func story(_ early: Bool, _ late: Bool) -> ThenAndNow.Story? {
            ThenAndNow(history: history(earlyIndoor: early, lateIndoor: late), log: TrainingLog(), today: today, usesHeartRate: true)?.story
        }
        #expect(story(false, false) == .easierHeart && story(true, true) == .easierHeart)
        #expect(story(true, false) == nil && story(false, true) == nil)
    }
}
