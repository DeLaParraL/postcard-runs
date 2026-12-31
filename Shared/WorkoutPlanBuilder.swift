import HealthKit
import RunnerKit
import WorkoutKit

/// Translates our plain run into the plan Apple's Workout app understands.
enum WorkoutPlanBuilder {
    static func plan(for run: PlannedRun, onTreadmill: Bool = false) -> WorkoutPlan {
        let blocks = run.blocks.map { block in
            IntervalBlock(steps: block.segments.map(step), iterations: block.times)
        }
        let workout = CustomWorkout(
            activity: .running,
            location: onTreadmill ? .indoor : .outdoor,
            displayName: run.name,
            warmup: WorkoutStep(goal: .time(run.warmup, .minutes)),
            blocks: blocks,
            cooldown: WorkoutStep(goal: .time(run.cooldown, .minutes))
        )
        return WorkoutPlan(.custom(workout))
    }

    private static func step(_ segment: Segment) -> IntervalStep {
        // The Watch buzzes when it moves between work (run) and recovery (walk).
        IntervalStep(segment.kind == .walk ? .recovery : .work, goal: .time(segment.minutes * 60, .seconds))
    }
}
