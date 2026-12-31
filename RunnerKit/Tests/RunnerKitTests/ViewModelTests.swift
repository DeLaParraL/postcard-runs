import Foundation
import Testing
@testable import RunnerKit

@MainActor @Suite struct Screens {
    private func open(_ sample: SampleData) async -> (AppModel, SampleServices) {
        let services = SampleServices(sample)
        let app = services.makeApp()
        await app.refresh()
        return (app, services)
    }

    @Test func aNewRunnerSetsUpAndGetsAFirstRun() async {
        let (app, services) = await open(.firstDay)
        #expect(app.setupStep == .goal && app.guidance == nil)
        app.choose(.firstFiveK)
        #expect(app.setupStep == .about)
        app.tellAbout(AboutRunner(birthYear: 1990, answer: .nonBinary))
        #expect(app.setupStep == .screening)
        app.finishScreening(needsDoctor: false)
        #expect(app.setupStep == .health && services.accessRequests == 0, "nothing is asked of Health before the runner agrees")
        await app.chooseHealth(true)
        #expect(app.setupStep == .start && services.accessRequests == 1)
        #expect(app.startingPoint?.isNewRunner == true && app.guidance == nil)
        StartingPointViewModel(start: app.startingPoint!, app: app).begin(.suggested)
        let today = TodayViewModel(app: app)
        #expect(today.title == "Run and walk for 30 minutes")
        #expect(today.asksHowYouFeel && today.asksAboutSleep && !today.showsNumbers)
    }
    @Test func screeningCanHoldThePlan() async {
        let (app, _) = await open(.firstDay)
        app.choose(.getFitter)
        app.tellAbout(AboutRunner(birthYear: 1990))
        app.finishScreening(needsDoctor: true)
        await app.chooseHealth(true)
        StartingPointViewModel(start: app.startingPoint!, app: app).begin(.canRunThirty)
        let today = TodayViewModel(app: app)
        #expect(today.mainAction == .confirmDoctor && !today.canRunAnyway)
        app.confirmDoctorCleared()
        #expect(today.mainAction == .sendToWatch)
    }
    @Test func decliningHealthStillWorks() async {
        let (app, services) = await open(.experiencedRunner)
        app.choose(.comfortable)
        app.tellAbout(AboutRunner(birthYear: 1990))
        app.finishScreening(needsDoctor: false)
        await app.chooseHealth(false)
        #expect(services.accessRequests == 0 && app.state.history == HealthHistory(), "Health is never opened")
        let start = StartingPointViewModel(start: app.startingPoint!, app: app)
        #expect(start.start.isNewRunner && start.facts.isEmpty && !start.explanation.contains("Apple Health"))
        start.begin(.suggested)
        let today = TodayViewModel(app: app)
        #expect(today.mainAction == .sendToWatch && today.canReportRun)
        app.finishRun(finishedEveryPart: true, feeling: .good)
        #expect(today.isDone && !today.canReportRun && app.state.profile.planPosition == 1)
        await app.refresh()
        #expect(services.accessRequests == 0)
        await app.chooseHealth(true)
        #expect(services.accessRequests == 1 && !app.state.history.workouts.isEmpty, "the choice can change later")
        await app.chooseHealth(false)
        #expect(app.state.history.workouts.isEmpty)
    }
    @Test func aRunDayFromMorningToStamp() async {
        let (app, services) = await open(.freshMorning)
        let today = TodayViewModel(app: app), before = today.stampsFilled
        await app.sendToWatch()
        #expect(app.sheet == .checkIn && services.sent.isEmpty, "asks how the runner feels before sending")
        await app.answer(.great)
        #expect(services.sent.count == 1)
        guard case .planSent(let run) = app.sheet else { Issue.record("expected the sent screen"); return }
        app.sheet = nil
        services.recordRun(minutes: run.totalMinutes)
        await app.refresh()
        #expect(app.sheet == .runFeedback)
        app.finishRun(finishedEveryPart: true, feeling: .good)
        #expect(today.isDone && today.mainAction == .none && today.stampsFilled == before + 1)
        #expect(!app.rewards.isEmpty && services.snapshot?.isDone == true)
        await app.refresh()
        #expect(app.sheet == nil)
    }
    @Test func feelingIllStopsTheSend() async {
        let (app, services) = await open(.freshMorning)
        await app.sendToWatch()
        await app.answer(.illness)
        #expect(services.sent.isEmpty && app.guidance?.activity == .rest)
    }
    @Test func aRestDayIsEarnedByLearning() async {
        let (app, services) = await open(.tiredMorning)
        let today = TodayViewModel(app: app)
        #expect(today.title == "Rest today" && today.mainAction == .rest && today.offersGoldLesson)
        #expect(today.factors.filter(\.isWarning).count == 2)
        let lesson = LessonViewModel(id: app.todaysLesson.id, app: app)!
        #expect(lesson.finishTitle == "Collect your stamp")
        lesson.showQuestion()
        lesson.choose(1 - lesson.lesson.question.correct)
        lesson.finish()
        #expect(!today.isDone, "a wrong answer doesn't finish the lesson")
        lesson.choose(lesson.lesson.question.correct)
        lesson.finish()
        #expect(today.isDone && LearnViewModel(app: app).saved.first?.id == lesson.lesson.id)
        #expect(services.snapshot?.title == "Resting today")
    }
    @Test func detailGrowsAtThirtyMinutes() async {
        let (app, _) = await open(.weekNine)
        let today = TodayViewModel(app: app), progress = ProgressViewModel(app: app)
        #expect(today.showsNumbers && today.showsNumbersNote && today.numbers.count == 3)
        #expect(progress.longest == "30 minutes" && progress.stage == .steady)
        #expect(progress.weeks.map(\.longestMinutes) == progress.weeks.map(\.longestMinutes).sorted())
        app.setDetail(.simple)
        #expect(!today.showsNumbers)
        #expect(PostcardsViewModel(app: app).earned.contains { $0.id == "nonstop-30" })
    }
    @Test func aFailedSendExplainsItself() async {
        let (app, services) = await open(.freshMorning)
        await app.answer(.okay)
        services.sendError = .notAllowed
        await app.sendToWatch()
        #expect(app.errorMessage?.contains("Settings") == true && app.sheet == nil)
    }
    @Test func theWidgetNeverShowsOldAdviceOrHealthConcerns() async throws {
        let (app, services) = await open(.freshMorning)
        let snapshot = try #require(services.snapshot)
        #expect(snapshot.kind == .run && snapshot.run != nil)
        #expect(snapshot.current(on: snapshot.day.adding(1)).run == nil)
        await app.answer(.emergency)
        #expect(services.snapshot?.title == "Your plan is paused")
        let data = try JSONEncoder().encode(snapshot)
        #expect(try JSONDecoder().decode(TodaySnapshot.self, from: data) == snapshot)
    }
    @Test func savedDataSurvivesARoundTrip() throws {
        let state = SampleData.weekNine.state(today: Day(Date()))
        #expect(try JSONDecoder().decode(TrainingLog.self, from: JSONEncoder().encode(state.log)) == state.log)
        #expect(try JSONDecoder().decode(RunnerProfile.self, from: JSONEncoder().encode(state.profile)) == state.profile)
    }
}
