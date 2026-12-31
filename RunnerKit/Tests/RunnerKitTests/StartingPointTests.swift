import Foundation
import Testing
@testable import RunnerKit

private func pastRun(_ ago: Int, _ minutes: Double?, km: Double? = nil) -> WorkoutRecord {
    WorkoutRecord(day: today.adding(-ago), kind: .run, minutes: (minutes ?? 20) + 5, kilometers: 4,
                  stretch: minutes.map { RunStretch(minutes: $0, kilometers: km ?? $0 / 7.5) })
}
private func start(_ runs: [WorkoutRecord]) -> StartingPoint { StartingPoint(history: HealthHistory(workouts: runs), today: today) }

@Suite struct StartingPoints {
    @Test func noRunsStartsAtTheBeginning() {
        let s = start([])
        #expect(s.isNewRunner && s.stage == .runWalk && s.planPosition == 0 && s.postcards.isEmpty)
        #expect(start([WorkoutRecord(day: today, kind: .walk, minutes: 60)]).isNewRunner)
    }
    @Test func aCasualRunnerSkipsWhatTheyCanDo() {
        let s = start([pastRun(4, 10), pastRun(9, 8), pastRun(15, 6)])
        #expect(s.stage == .runWalk)
        #expect(RunPlanner.runWalkPlan[s.planPosition].longestNonstop <= 10)
        #expect(RunPlanner.runWalkPlan[s.planPosition + 1].longestNonstop > 10)
        #expect(s.postcards.map(\.id).sorted() == ["first-run", "nonstop-10", "nonstop-5"])
    }
    @Test func thirtyMinutesIsSteadyAndOftenIsBuild() {
        #expect(start([pastRun(3, 32), pastRun(12, 30)]).stage == .steady)
        #expect(start((0..<14).map { pastRun(2 + $0 * 3, 34) }).stage == .build)
    }
    @Test func oldFitnessDoesNotCountButOldPostcardsDo() {
        let s = start([pastRun(120, 45), pastRun(130, 40)])
        #expect(s.stage == .runWalk && s.planPosition == 0 && s.bestNonstop == 45)
        #expect(s.postcards.contains { $0.id == "nonstop-30" } && s.postcards.contains { $0.id == "first-5k" })
        #expect(s.postcards.first?.day == today.adding(-130))
    }
    @Test func aBreakStartsAWeekEasier() {
        #expect(start([pastRun(20, 10)]).planPosition == start([pastRun(3, 10)]).planPosition - 3)
    }
    @Test func runsWithoutDetailStartGently() {
        let s = start([pastRun(3, nil), pastRun(6, nil)])
        #expect(!s.isNewRunner && s.planPosition == 0 && s.stage == .runWalk)
    }
    /// The start never asks for a longer nonstop run than the runner did lately.
    @Test func theFirstRunIsAlwaysWithinReach() {
        for minutes in stride(from: 1.0, to: 90, by: 1) {
            for count in [1, 5, 14] { for goal in Goal.allCases {
                var state = RunnerState(profile: RunnerProfile(goal: goal), history: HealthHistory(workouts: (0..<count).map { pastRun(2 + $0 * 3, minutes) }))
                state.begin(at: StartingPoint(history: state.history, today: today), choice: .suggested, today: today)
                let run = RunPlanner().next(state.profile, log: state.log, history: state.history, today: today)
                #expect(run.longestNonstop <= max(minutes * 1.1, 1), "\(minutes) minutes led to \(run.longestNonstop)")
            }}
        }
    }
    @Test func easierIsEasier() {
        for s in [start([pastRun(4, 20)]), start([pastRun(3, 32)]), start((0..<14).map { pastRun(2 + $0 * 3, 34) })] {
            let easier = s.adjusted(.easier, settings: .init())
            #expect(easier.stage < s.stage || easier.position < s.planPosition)
        }
        #expect(start([]).adjusted(.canRunThirty, settings: .init()).stage == .steady)
    }
}

@Suite struct ReadingRuns {
    @Test func stepsSeparateRunningFromWalking() {
        let steps = Array(repeating: 110.0, count: 5) + Array(repeating: 162, count: 12) + Array(repeating: 105, count: 3) + Array(repeating: 158, count: 7)
        let meters = steps.map { $0 >= 140 ? 130.0 : 85 }
        #expect(RunAnalyzer.longestStretch(steps: steps, meters: meters) == RunStretch(minutes: 12, kilometers: 1.56))
    }
    @Test func aCrossingDoesNotEndTheStretchButAWalkDoes() {
        let run = Array(repeating: 160.0, count: 10)
        #expect(RunAnalyzer.longestStretch(steps: run + [40] + run, meters: [])?.minutes == 21)
        #expect(RunAnalyzer.longestStretch(steps: run + [100, 100] + run, meters: [])?.minutes == 10)
    }
    @Test func plannedWalkingBreaksAreNotCrossings() {
        let runWalk: [Double] = (0..<30).map { $0 % 5 == 4 ? 105 : 160 }
        #expect(RunAnalyzer.longestStretch(steps: runWalk, meters: [])?.minutes == 4)
    }
    @Test func distanceIsTheFallbackAndNothingMeansUnknown() {
        #expect(RunAnalyzer.longestStretch(steps: [], meters: [140, 140, 60, 60, 60, 140])?.minutes == 2)
        #expect(RunAnalyzer.longestStretch(steps: [0, 0], meters: [0, 0]) == nil)
        #expect(RunAnalyzer.longestStretch(steps: [100, 105], meters: [])?.minutes == 0)
    }
}

@MainActor @Suite struct FirstOpen {
    private func open(_ sample: SampleData, goal: Goal) async -> (AppModel, StartingPointViewModel, SampleServices) {
        let services = SampleServices(sample), app = services.makeApp()
        app.choose(goal)
        app.tellAbout(AboutRunner(birthYear: 1990))
        app.finishScreening(needsDoctor: false)
        await app.chooseHealth(true)
        return (app, StartingPointViewModel(start: app.startingPoint!, app: app), services)
    }
    @Test func anExperiencedRunnerIsRecognized() async {
        let (app, screen, services) = await open(.experiencedRunner, goal: .firstFiveK)
        #expect(screen.stage == .build && screen.facts.count == 5 && screen.knowsRecovery)
        #expect(screen.postcards.count == 6 && screen.goal.fraction == 1)
        #expect(app.guidance == nil && services.profile.postcards.isEmpty, "nothing is decided until the runner agrees")
        screen.begin(.suggested)
        #expect(app.startingPoint == nil && app.guidance != nil && app.rewards.isEmpty)
        #expect(services.profile.stage == .build && services.profile.postcards.count == 6)
        #expect(TodayViewModel(app: app).showsNumbers)
        await app.refresh()
        #expect(app.startingPoint == nil, "the question comes only once")
    }
    @Test func aCasualRunnerCanChoose() async {
        let (app, screen, _) = await open(.casualRunner, goal: .runFarther)
        #expect(screen.stage == .runWalk && screen.canStartEasier && screen.canSkipAhead)
        #expect((0.01..<1).contains(screen.goal.fraction!))
        screen.begin(.canRunThirty)
        #expect(app.state.profile.stage == .steady)
    }
    @Test func aPlanFromAnotherPhoneIsKept() async {
        let services = SampleServices(.experiencedRunner)
        services.profile = RunnerProfile(goal: .getFitter)
        services.profile.planPosition = 9
        let app = services.makeApp()
        app.tellAbout(AboutRunner(birthYear: 1990))
        app.finishScreening(needsDoctor: false)
        await app.chooseHealth(true)
        #expect(app.startingPoint == nil && app.state.profile.planPosition == 9 && app.guidance != nil)
    }
    @Test func anOlderSavedLogStillOpens() throws {
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(TrainingLog())) as? [String: Any])
        for new in ["choseStartingPoint", "about", "usesHealth"] { object[new] = nil }
        let log = try JSONDecoder().decode(TrainingLog.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(log.choseStartingPoint == nil && log.about == nil)
    }
}
