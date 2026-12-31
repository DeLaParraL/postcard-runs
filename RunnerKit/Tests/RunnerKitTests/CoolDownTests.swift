import Testing
@testable import RunnerKit

@Suite struct CoolDownTests {
    private func run(_ minutes: Double, _ style: PlannedRun.Style = .easy) -> PlannedRun {
        PlannedRun(name: "Run", style: style, blocks: [Block([Segment(.run, minutes)])])
    }

    @Test func longerRunsGetALongerWalk() {
        #expect([20, 30, 31, 60, 61, 120, 121, 200].map { run($0).cooldown } == [5, 5, 7, 7, 10, 10, 15, 15])
    }

    @Test func fasterRunsGetAtLeastTen() {
        #expect(run(20, .faster).cooldown == 10)
        #expect(VO2MaxPlan.weeks.enumerated().allSatisfy { $1.session(week: $0).cooldown == 10 })
    }

    @Test func beginnersKeepFiveMinutes() {
        #expect(RunPlanner.runWalkPlan.allSatisfy { $0.cooldown == 5 })
    }

    /// Race plans count the walks in the day's distance, so a longer cool-down must not make the day longer.
    @Test func splittingATotalNeverChangesIt() {
        for style in [PlannedRun.Style.easy, .longer] {
            for total in stride(from: 20.0, through: 240, by: 1) {
                let (main, cooldown) = CoolDown.split(total: total, style: style)
                #expect(5 + main + cooldown == total)
                #expect(cooldown >= CoolDown.minutes(after: main, style: style))
            }
        }
    }

    @Test func racesHaveNoStepButStillSayToKeepWalking() {
        var race = PlannedRun(name: "Race", style: .longer, warmup: 0, blocks: [Block([Segment(.run, 60)])], cooldown: 0)
        race.race = RaceStep(plan: .tenK, week: 0, kilometers: 10, isLong: true, isFull: true, isRace: true)
        #expect(!race.stepsWithWalks.contains { $0.contains("Cool down") })
        #expect(CoolDown.why(race)?.contains("keep walking") == true)
    }

    @Test func theReasonMatchesTheRun() {
        #expect(CoolDown.why(run(20))?.contains("longer today") == false)
        #expect(CoolDown.why(run(45))?.contains("the run is longer") == true)
        #expect(CoolDown.why(run(20, .faster))?.contains("the run is harder") == true)
        #expect(run(45).stepsWithWalks.last == "Cool down with a 7 minute walk")
    }
}
