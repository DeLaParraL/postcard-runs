import HealthKit
import RunnerKit
import WorkoutKit

/// Translates our plain run into the plan Apple's Workout app understands.
enum WorkoutPlanBuilder {
    static func plan(for run: PlannedRun, onTreadmill: Bool = false) -> WorkoutPlan {
        if run.isRealRace { return racePlan(for: run) }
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

    /// A race starts at the line and ends when the runner stops it, so the last step has no end.
    private static func racePlan(for run: PlannedRun) -> WorkoutPlan {
        var blocks: [IntervalBlock]
        if run.hasWalkBreaks {
            blocks = run.blocks.map { IntervalBlock(steps: $0.segments.map(step), iterations: $0.times) }
            blocks.append(IntervalBlock(steps: [IntervalStep(.work, goal: .open)], iterations: 1))
        } else {
            let parts = PacePlan(distance: run.race?.plan ?? .firstFiveK, usualPace: nil).parts
            let steps = parts.enumerated().map { index, part in
                let goal: WorkoutGoal = index == parts.count - 1 ? .open : .distance(part.to - part.from, .kilometers)
                return IntervalStep(.work, step: WorkoutStep(goal: goal, displayName: part.name))
            }
            blocks = [IntervalBlock(steps: steps, iterations: 1)]
        }
        return WorkoutPlan(.custom(CustomWorkout(activity: .running, location: .outdoor, displayName: run.name, warmup: nil, blocks: blocks, cooldown: nil)))
    }

    private static func step(_ segment: Segment) -> IntervalStep {
        // The Watch buzzes when it moves between work (run) and recovery (walk).
        IntervalStep(segment.kind == .walk ? .recovery : .work, goal: .time(segment.minutes * 60, .seconds))
    }
}
