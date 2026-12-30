import Foundation
@testable import RunnerKit

let today = Day(number: 10_000)

/// A runner whose normal days are steady: resting heart rate 64, HRV about 48, 7.5 hours of sleep.
func normalHistory(runsDaysAgo: [Int] = [2], sleep: Double? = 7.5, restingYesterday: Double = 64, recentHRV: Double = 48) -> HealthHistory {
    var history = HealthHistory()
    for ago in 0..<40 {
        history.restingHeartRate[today.adding(-ago)] = 64
        // Alternates a little, because a real range is never zero wide.
        history.heartRateVariability[today.adding(-ago)] = ago < 7 ? recentHRV : (ago.isMultiple(of: 2) ? 44 : 52)
        history.sleepHours[today.adding(-ago)] = 7.5
    }
    history.restingHeartRate[today.adding(-1)] = restingYesterday
    history.sleepHours[today] = sleep
    history.workouts = runsDaysAgo.map { WorkoutRecord(day: today.adding(-$0), kind: .run, minutes: 30) }
    return history
}

func result(daysAgo: Int, _ run: PlannedRun = RunPlanner.easy(30), feeling: RunFeeling = .good, finished: Bool = true, km: Double? = nil) -> RunResult {
    RunResult(day: today.adding(-daysAgo), run: run, finishedEveryPart: finished, feeling: feeling, kilometers: km)
}

func guidance(_ profile: RunnerProfile = RunnerProfile(goal: .firstFiveK), history: HealthHistory = normalHistory(),
              checkIn: CheckIn? = nil, edit: (inout TrainingLog) -> Void = { _ in }) -> Guidance {
    var log = TrainingLog()
    if let checkIn { log.checkIns[today] = checkIn }
    edit(&log)
    return GuidanceEngine().guidance(for: DayContext(today: today, profile: profile, log: log, history: history))
}
