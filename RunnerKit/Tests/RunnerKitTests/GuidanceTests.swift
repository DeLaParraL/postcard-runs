import Testing
@testable import RunnerKit

/// The twelve worked example days from the rules document, in the same order.
@Suite struct ExampleDays {
    @Test func freshMorning() {
        let g = guidance()
        #expect(g.rule == .nextRun && g.activity.kind == .run && g.signs.isEmpty)
    }
    @Test func dayAfterARun() {
        #expect(guidance(history: normalHistory(runsDaysAgo: [1])).activity == .walk(minutes: 20...30))
    }
    @Test func oneShortNight() {
        let g = guidance(history: normalHistory(sleep: 5.5))
        #expect(g.rule == .repeatRun && g.signs == [.sleep])
    }
    @Test func twoSigns() {
        let g = guidance(history: normalHistory(sleep: 5.7, restingYesterday: 70))
        #expect(g.rule == .someSigns && g.activity.kind == .walk && g.signs.count == 2)
    }
    @Test func everythingIsOff() {
        let g = guidance(history: normalHistory(sleep: 5.2, restingYesterday: 71, recentHRV: 37), checkIn: .tiredOrSore)
        #expect(g.rule == .manySigns && g.activity == .rest && g.signs.count == 4)
    }
    @Test func chestyCough() {
        let g = guidance(history: normalHistory(restingYesterday: 69), checkIn: .illness)
        #expect(g.rule == .unwell && g.activity == .rest)
    }
    @Test func firstDayWithTheApp() {
        let g = guidance(history: HealthHistory(), checkIn: .great)
        #expect(g.rule == .nextRun && g.activity == .run(RunPlanner.runWalkPlan[0]))
    }
    @Test func backAfterSixteenDays() {
        var profile = RunnerProfile(goal: .firstFiveK)
        profile.planPosition = 10
        let g = guidance(profile, history: normalHistory(runsDaysAgo: [16]))
        #expect(g.rule == .repeatRun && g.activity == .run(RunPlanner.runWalkPlan[6]))
    }
    @Test func threeRunsDone() {
        var profile = RunnerProfile(goal: .firstFiveK)
        profile.stage = .steady
        let g = guidance(profile, history: normalHistory(runsDaysAgo: [2, 4, 6]))
        #expect(g.rule == .weekIsFull && g.activity == .strength(minutes: 15...20))
    }
    @Test func strongDayWhenBuilding() {
        var profile = RunnerProfile(goal: .getFitter)
        profile.stage = .build
        guard case .run(let run) = guidance(profile).activity else { Issue.record("expected a run"); return }
        #expect(run.style == .faster)
    }
    @Test func chestTightness() {
        let g = guidance(checkIn: .emergency)
        #expect(g.rule == .getHelp && g.activity == .getHelp && !g.canChooseRun)
    }
    @Test func feelsGreatButNumbersDisagree() {
        let g = guidance(history: normalHistory(restingYesterday: 70, recentHRV: 38), checkIn: .great)
        #expect(g.rule == .someSigns && g.activity.kind == .walk && g.canChooseRun)
    }
}

@Suite struct RuleDetails {
    @Test func onlyADoctorsClearanceLiftsTheHold() {
        #expect(guidance { $0.needsDoctor = true }.activity == .seeDoctor)
    }
    @Test func missingDataIsNeverASign() {
        #expect(guidance(history: normalHistory(sleep: nil)).signs.isEmpty)
        #expect(guidance(history: HealthHistory(workouts: normalHistory().workouts)).signs.isEmpty)
    }
    @Test func theSleepQuestionFillsAGap() {
        #expect(guidance(history: normalHistory(sleep: nil)) { $0.sleptEnough[today] = false }.signs == [.sleep])
        // Health data wins over the answer.
        #expect(guidance(history: normalHistory(sleep: 8)) { $0.sleptEnough[today] = false }.signs.isEmpty)
    }
    @Test func sleepLimits() {
        #expect(guidance(history: normalHistory(sleep: 6)).signs == [.sleep])
        #expect(guidance(history: normalHistory(sleep: 6.1)).signs.isEmpty)
        #expect(guidance(history: normalHistory(sleep: 3.9)).activity.kind == .walk)
    }
    @Test func heartRateNeedsTwoWeeksOfData() {
        var history = normalHistory(restingYesterday: 80)
        for ago in 14..<40 { history.restingHeartRate[today.adding(-ago)] = nil }
        #expect(guidance(history: history).signs.isEmpty)
    }
    @Test func headColdMeansAWalk() { #expect(guidance(checkIn: .headCold).activity.kind == .walk) }
    @Test func veryHardRunIsRepeated() {
        let last = RunPlanner.runWalkPlan[3]
        #expect(guidance { $0.results = [result(daysAgo: 2, last, feeling: .veryHard)] }.activity == .run(last))
    }
    @Test func hardRunsAreFollowedByADayOff() {
        var profile = RunnerProfile(goal: .runFarther)
        profile.stage = .build
        var hard = RunPlanner.easy(33)
        hard.style = .longer
        #expect(guidance(profile, history: normalHistory(runsDaysAgo: [1])) { $0.results = [result(daysAgo: 1, hard)] }.activity.kind == .walk)
        #expect(guidance(profile, history: normalHistory(runsDaysAgo: [1])) { $0.results = [result(daysAgo: 1)] }.activity.kind == .run)
    }
    @Test func aRepeatDayIsNeverAHardRun() {
        var profile = RunnerProfile(goal: .getFitter)
        profile.stage = .build
        var hard = RunPlanner.easy(33)
        hard.style = .longer
        guard case .run(let run) = guidance(profile, history: normalHistory(sleep: 5.5), edit: { $0.results = [result(daysAgo: 2, hard)] }).activity
        else { Issue.record("expected a run"); return }
        #expect(run.style == .easy)
    }
    @Test func fiveLowDaysSuggestADoctor() {
        let low = normalHistory(sleep: 5, restingYesterday: 72)
        #expect(!guidance(history: low).suggestsDoctor)
        #expect(guidance(history: low) { log in
            for ago in 1...4 { log.entries[today.adding(-ago)] = DayEntry(suggested: .walk, heldBackBySigns: true) }
        }.suggestsDoctor)
    }

    /// Every combination gives an answer that respects the safety rules.
    @Test func everyCombinationIsSafe() {
        var checked = 0
        for stage in Stage.allCases { for goal in Goal.allCases { for checkIn in [nil] + CheckIn.allCases.map(Optional.some) {
            for sleep in [nil, 3.5, 5.5, 7.5] { for resting in [64.0, 72] { for hrv in [48.0, 36] {
                for runs in [[], [0], [1], [2], [1, 3], [2, 4, 6], [2, 3, 4, 6], [9], [20]] { for doctor in [false, true] {
                    var profile = RunnerProfile(goal: goal)
                    profile.stage = stage
                    let g = guidance(profile, history: normalHistory(runsDaysAgo: runs, sleep: sleep, restingYesterday: resting, recentHRV: hrv), checkIn: checkIn) { $0.needsDoctor = doctor }
                    checked += 1
                    let runs_ = g.activity.kind == .run
                    let blocked = doctor || checkIn == .emergency || checkIn == .illness || checkIn == .pain || checkIn == .headCold || runs.contains(0)
                    if runs_ && (blocked || (stage < .build && runs.contains(1)) || g.signs.count >= 2) { Issue.record("unsafe run: \(g)") }
                    if (doctor || checkIn == .emergency) && g.canChooseRun { Issue.record("override allowed: \(g)") }
                    if g.reason.isEmpty { Issue.record("no reason: \(g)") }
                }}
            }}}
        }}}
        #expect(checked == 3 * Goal.allCases.count * 8 * 4 * 2 * 2 * 9 * 2)
    }
}

@Suite struct Planning {
    @Test func thePlanGrowsGently() {
        let plan = RunPlanner.runWalkPlan
        #expect(plan.count == 27)
        #expect(plan.suffix(3).allSatisfy { $0.longestNonstop == 30 })
        #expect(plan[0].longestNonstop == 1 && plan[0].totalMinutes == 30)
        #expect(plan.allSatisfy { (25...40).contains($0.totalMinutes) })
    }
    @Test func nothingGrowsMoreThanTenPercent() {
        var profile = RunnerProfile(goal: .runFarther)
        profile.stage = .build
        for longest in stride(from: 20.0, through: 90, by: 1) {
            var log = TrainingLog()
            log.results = [result(daysAgo: 8, RunPlanner.easy(longest))]
            let run = RunPlanner().next(profile, log: log, history: .init(), today: today)
            #expect(run.longestNonstop <= longest * 1.1 + 0.001)
        }
    }
    @Test func stayingActiveHasNoHardRuns() {
        var profile = RunnerProfile(goal: .feelBetter)
        profile.stage = .build
        #expect(RunPlanner().next(profile, log: .init(), history: .init(), today: today).style == .easy)
    }
    @Test func stepsReadNaturally() {
        #expect(RunPlanner.runWalkPlan[0].steps == ["8 times: run 1 min, walk 90 sec"])
    }
}
