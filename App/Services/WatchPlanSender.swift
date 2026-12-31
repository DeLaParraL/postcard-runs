import Foundation
import RunnerKit
import WorkoutKit

/// Puts today's run in the Workout app on the runner's Apple Watch.
struct WatchPlanSender: PlanSending {
    func send(_ run: PlannedRun, onTreadmill: Bool) async throws {
        guard WorkoutScheduler.isSupported else { throw PlanSendingError.notSupported }
        let scheduler = WorkoutScheduler.shared
        var access = await scheduler.authorizationState
        if access == .notDetermined { access = await scheduler.requestAuthorization() }
        guard access == .authorized else { throw PlanSendingError.notAllowed }

        // Only today's run should be waiting on the Watch.
        await scheduler.removeAllWorkouts()
        let soon = Date().addingTimeInterval(60)
        let when = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day, .hour, .minute], from: soon)
        await scheduler.schedule(WorkoutPlanBuilder.plan(for: run, onTreadmill: onTreadmill), at: when)
    }
}
