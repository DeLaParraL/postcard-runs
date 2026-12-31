import Foundation
import Testing
@testable import RunnerKit

@MainActor @Suite struct LiveRun {
    let edges = [134, 145, 157, 168]

    /// Runs a whole workout, one second at a time, and notes when each cue came.
    private func play(_ run: PlannedRun, edges: [Int]? = [134, 145, 157, 168], rate: (Double) -> Double?) -> [(at: Double, cue: RunCoach.Cue)] {
        var coach = RunCoach(run: run, edges: edges), cues: [(at: Double, cue: RunCoach.Cue)] = []
        for second in stride(from: 0.0, through: coach.timeline.total + 60, by: 1) {
            if let cue = coach.update(elapsed: second, rate: rate(second)) { cues.append((second, cue)) }
        }
        return cues
    }
    private let easy = PlannedRun(name: "Easy", blocks: [Block([Segment(.run, 10)])])

    @Test func theTimelineMatchesThePlan() {
        for run in RunPlanner.runWalkPlan + [easy] {
            let timeline = RunTimeline(run)
            #expect(Int((timeline.total / 60).rounded()) == run.totalMinutes)
            #expect(zip(timeline.steps, timeline.steps.dropFirst()).allSatisfy { $0.end == $1.start })
        }
    }

    @Test func oneCuePerChangeAndNoneWhenCalm() {
        #expect(play(easy) { _ in 130 }.map(\.cue) == [.change(.run), .change(.walk), .change(nil)])
        #expect(play(easy) { _ in 130 }.map(\.at) == [300, 900, 1200])
        // Week one: 8 runs of a minute, each followed by a walk. The last walk flows into the cool down.
        #expect(play(RunPlanner.runWalkPlan[0]) { _ in 130 }.count == 17)
    }

    @Test func tooFastTapsAfterAWhileAndNotTooOften() {
        let cues = play(easy) { $0 >= 400 && $0 < 700 ? 150 : 130 }.filter { $0.cue == .easeOff }
        #expect(cues.map(\.at) == [415, 535, 655])
    }

    @Test func aShortSpikeDoesNothing() {
        #expect(!play(easy) { Int($0) % 20 < 10 ? 150 : 130 }.contains { $0.cue == .easeOff })
    }

    @Test func walkingAndMissingReadingsNeverTap() {
        #expect(!play(easy) { $0 < 300 || $0 >= 900 ? 180 : 130 }.contains { $0.cue == .easeOff })
        #expect(!play(easy) { _ in nil }.contains { $0.cue == .easeOff })
        #expect(!play(easy, edges: nil) { _ in 190 }.contains { $0.cue == .easeOff })
        var coach = RunCoach(run: easy, edges: edges)
        for second in 300...400 { #expect(coach.update(elapsed: Double(second), rate: 190, age: 30) == nil) }
        #expect(coach.zone == nil)
    }

    @Test func theTwoAlertsNeverTouch() {
        for run in RunPlanner.runWalkPlan {
            let cues = play(run) { _ in 175 }
            for (index, one) in cues.enumerated() where one.cue == .easeOff {
                #expect(index == 0 || one.at - cues[index - 1].at >= RunCoach.gapAfterChange)
            }
        }
    }

    @Test func theLimitFitsTheRun() {
        func limit(_ run: PlannedRun) -> Int? { RunCoach(run: run, edges: edges).limit }
        let quick = PlannedRun(name: "Strong", style: .faster, blocks: [Block([Segment(.quick, 1), Segment(.walk, 1)], times: 6)])
        let strong = PlannedRun(name: "Strong", style: .faster, blocks: [Block([Segment(.quick, 4), Segment(.run, 3)], times: 4)])
        let long = PlannedRun(name: "Long", style: .longer, blocks: [Block([Segment(.run, 50)])])
        #expect(limit(easy) == 2 && limit(long) == 3 && limit(strong) == 4 && limit(quick) == nil)
        #expect(!play(strong) { _ in 160 }.contains { $0.cue == .easeOff } && play(strong) { _ in 175 }.contains { $0.cue == .easeOff })
        #expect(!play(quick) { _ in 190 }.contains { $0.cue == .easeOff })
    }

    @Test func aRaceIsOnlyHeldBackEarly() {
        var race = PlannedRun(name: "Race", style: .longer, warmup: 0, blocks: [Block([Segment(.run, 60)])], cooldown: 0)
        race.race = RaceStep(plan: .tenK, week: 1, kilometers: 10, isLong: true, isFull: true, isRace: true)
        let taps = play(race) { _ in 180 }.filter { $0.cue == .easeOff }.map(\.at)
        #expect(!taps.isEmpty && taps.allSatisfy { $0 < 1800 })
    }

    @Test func theColorDoesNotFlicker() {
        var coach = RunCoach(run: easy, edges: edges)
        let zones = [144, 145, 144, 144, 143, 142, 133, 131].enumerated().map { second, rate in
            _ = coach.update(elapsed: Double(second), rate: Double(rate))
            return coach.zone
        }
        #expect(zones == [2, 3, 3, 3, 3, 2, 2, 1])
    }

    @Test func theWordsStandWithoutTheColor() {
        let live = LiveRunViewModel(run: easy, edges: edges)
        for second in 0...400 { _ = live.update(elapsed: Double(second), rate: 140) }
        #expect(live.zone == 2 && live.headline == "Easy" && live.stepName == "Run" && live.clock == "8:20" && live.heartRate == 140)
        for second in 401...420 { _ = live.update(elapsed: Double(second), rate: 160) }
        #expect(live.headline == "Ease off" && live.zone == 4 && live.accessibilityLabel.contains("Zone 4"))
        let byFeel = LiveRunViewModel(run: easy, edges: nil)
        for second in 0...400 { _ = byFeel.update(elapsed: Double(second), rate: 180) }
        #expect(byFeel.zone == nil && byFeel.heartRate == nil && byFeel.headline == "Easy enough to talk" && !byFeel.shouldEaseOff)
    }

    @Test func thePracticeRunShowsEverything() {
        let live = LiveRunViewModel(run: PracticeRun.run, edges: PracticeRun.edges)
        var cues: [RunCoach.Cue] = [], zones: Set<Int> = []
        for second in stride(from: 0, through: 400, by: PracticeRun.speed) {
            if let cue = live.update(elapsed: second, rate: PracticeRun.rate(at: second)) { cues.append(cue) }
            live.zone.map { _ = zones.insert($0) }
        }
        #expect(cues == [.change(.run), .easeOff, .change(.walk), .change(.run), .change(.walk), .change(nil)], "\(cues)")
        #expect(zones == [1, 2, 3, 4, 5])
    }

    @Test func theWarmUpMovesFitInsideTheWalk() {
        let live = LiveRunViewModel(run: easy, edges: edges)
        var cues: [(at: Int, cue: RunCoach.Cue)] = [], names: [Int: String] = [:]
        for second in 0...320 {
            if let cue = live.update(elapsed: Double(second), rate: 120) { cues.append((second, cue)) }
            names[second] = live.move?.name
        }
        #expect(cues.map(\.at) == [180, 210, 240, 270, 300] && cues.last?.cue == .change(.run) && cues.dropLast().allSatisfy { $0.cue == .move })
        #expect(names[179] == nil && names[180] == "March" && names[299] == "Gentle twists" && names[300] == nil)
        var short = easy
        short.warmup = 2
        let quick = LiveRunViewModel(run: short, edges: edges)
        for second in 0...120 { _ = quick.update(elapsed: Double(second), rate: 120); #expect(quick.move == nil) }
    }

    @Test func eachStretchGetsItsTime() {
        #expect(GuidedMove.at(0, in: GuidedMove.stretches)?.left == 30 && GuidedMove.at(119, in: GuidedMove.stretches)?.left == 1)
        #expect(GuidedMove.at(120, in: GuidedMove.stretches) == nil && GuidedMove.at(-1, in: GuidedMove.warmUp) == nil)
    }

    // MARK: What the iPhone sends

    @Test func theWatchGetsRangesAndTheWidgetDoesNot() async throws {
        let services = SampleServices(.freshMorning)
        let app = services.makeApp()
        await app.refresh()
        app.setGoesByFeel(false)
        let snapshot = try #require(services.snapshot)
        #expect(snapshot.watch?.edges == HeartZonesViewModel(app: app).zones?.edges && snapshot.watch?.edges?.count == 4)
        #expect(snapshot.forWidget.watch == nil && snapshot.forWidget.run == snapshot.run)
        #expect(snapshot.current(on: snapshot.day.adding(1)).watch == nil)
        app.setGoesByFeel(true)
        #expect(services.snapshot?.watch == WatchGuide(), "no ranges, and no nagging about them")
    }

    @Test func routesNeedTheirOwnYes() async {
        let services = SampleServices(.freshMorning)
        let app = services.makeApp()
        await app.refresh()
        await app.setUsesRoutes(false)
        #expect(services.snapshot?.watch != nil && services.snapshot?.watch?.recordsRoute == nil)
        await app.setUsesRoutes(true)
        #expect(services.snapshot?.watch?.recordsRoute == true && services.snapshot?.forWidget.watch == nil)
        await app.setUsesRoutes(false)
        #expect(services.snapshot?.watch?.recordsRoute == nil)
        await app.chooseHealth(false)
        await app.setUsesRoutes(true)
        #expect(services.snapshot?.watch == nil)
    }

    @Test func aConditionOrNoHealthKeepsRangesAway() async {
        let services = SampleServices(.freshMorning)
        let app = services.makeApp()
        await app.refresh()
        app.finishScreening(needsDoctor: true)
        #expect(services.snapshot?.watch?.edges == nil)
        await app.chooseHealth(false)
        #expect(services.snapshot?.watch == nil)
    }
}
