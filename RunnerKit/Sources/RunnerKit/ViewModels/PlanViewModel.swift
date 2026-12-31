import Foundation
import Observation

/// Extra warning signs. Everyone sees all of them; the answer about sex only changes the order.
public struct WarningTip: Identifiable, Equatable, Sendable {
    public var id: String { title }
    public var title: String
    public var text: String

    static let bone = WarningTip(title: "Pain in one spot on a bone", text: "Stop running and see a doctor, especially if it keeps getting worse. In studies, female runners had about twice the risk of bone stress injuries.")
    static let periods = WarningTip(title: "Missed periods", text: "Missing periods, or more than 45 days between them, can mean your body isn't getting enough food for the training. See a doctor.")
    static let achilles = WarningTip(title: "Pain above the heel", text: "Ease off if the back of your ankle is sore or stiff. In studies, male runners had about twice the risk of Achilles tendon pain.")
    static let heart = WarningTip(title: "Chest pain, fainting or unusual breathlessness", text: "Stop and call emergency services. This is rare in races, and more common in men and in full marathons.")
    static let food = WarningTip(title: "Always tired, or losing weight without trying", text: "Longer training needs more food. Eating too little can harm any runner.")

    static func all(for answer: AboutRunner.Answer?) -> [WarningTip] {
        switch answer {
        case .male: [heart, achilles, bone, food, periods]
        case .female: [heart, bone, periods, food, achilles]
        case .nonBinary, .notSaid, nil: [heart, bone, achilles, food, periods]
        }
    }
}

public struct Source: Identifiable, Equatable, Sendable {
    public var id: String { url }
    public var claim: String
    public var name: String
    public var url: String
}

/// The page that explains the runner's plan and where its numbers come from.
@MainActor @Observable
public final class PlanViewModel {
    public struct Step: Identifiable, Equatable, Sendable {
        public enum Status: Sendable { case done, now, ahead }
        public var id: String { name }
        public var name: String
        public var summary: String
        public var status: Status
    }
    public struct WeekRow: Identifiable, Equatable, Sendable {
        public var id: Int
        public var title: String
        public var detail: String
        public var note: String?
        public var isNow: Bool
        public var isDone: Bool
    }

    private let app: AppModel
    public init(app: AppModel) { self.app = app }

    private var state: RunnerState { app.state }
    private var coach: RaceCoach { state.engine.planner.coach(state.profile, log: state.log, history: state.history, today: app.today) }
    private var goalPlan: RacePlan? { RacePlan.plan(for: state.profile.goal, moreRecovery: coach.moreRecovery) }

    public var title: String { state.profile.goal?.name ?? "Your plan" }
    public var progress: GoalProgress { GoalProgress(state, today: app.today) }

    public var overview: String {
        let runs = state.engine.planner.runsPerWeek(state.profile, log: state.log, history: state.history, today: app.today)
        switch state.profile.goal {
        case .tenK, .halfMarathon, .marathon:
            guard let plan = goalPlan else { return "" }
            return "The \(plan.goal.shortName) plan itself is \(plan.weeks.count) weeks, with \(plan.runsPerWeek) runs a week. The longest training run is \(GoalProgress.kilometers(plan.longestTraining)). Every training run is easy, and walking is always allowed."
        case .comfortable, .feelBetter:
            return "\(runs == 2 ? "Two" : "Two or three") short sessions a week, with walking whenever you want. There is no end date. In a large study, people who ran even less than 51 minutes a week tended to live longer than people who didn't run."
        case .getFitter:
            return "Easy running builds your base first. Then come 12 weeks with one hard session, one longer easy run and \(coach.moreRecovery ? "nothing else, because more recovery is on" : "one short easy run"). After that, the last four weeks repeat to keep what you built."
        default:
            return "Up to \(runs) runs a week, with a day off after anything harder."
        }
    }

    /// Everything on the way to a race, so a new runner sees that a marathon takes about a year.
    public var steps: [Step] {
        if state.profile.goal == .getFitter {
            let stage = state.profile.stage
            func status(_ step: Stage) -> Step.Status { step < stage ? .done : step == stage ? .now : .ahead }
            return [Step(name: "Run 30 minutes", summary: "Short runs and walks that grow over nine weeks or more", status: status(.runWalk)),
                    Step(name: "Make it steady", summary: "Six weeks or more of easy 30-minute runs", status: status(.steady)),
                    Step(name: "12-week VO2 max plan", summary: "One hard session a week, from 6 x 1 minute up to 4 x 4 minutes", status: status(.build))]
        }
        let path = RaceCoach.path(to: state.profile.goal)
        guard !path.isEmpty else { return [] }
        let stage = state.profile.stage
        var steps = [Step(name: "Run 30 minutes", summary: "Short runs and walks that grow over nine weeks or more", status: stage == .runWalk ? .now : .done)]
        // A plan the runner never needed counts as done, because a longer one is already open.
        let current = path.firstIndex { $0.goal == state.profile.racePlan }
        for (index, plan) in path.enumerated() {
            let status: Step.Status = if let current {
                index < current || (index == current && coach.isFinished) ? .done : index == current ? .now : .ahead
            } else { .ahead }
            steps.append(Step(name: "\(plan.goal.shortName.prefix(1).uppercased())\(plan.goal.shortName.dropFirst()) plan",
                              summary: "\(RacePlan.plan(for: plan.goal, moreRecovery: coach.moreRecovery)!.weeks.count) weeks, after a \(GoalProgress.kilometers(plan.base)) run", status: status))
        }
        return steps
    }

    /// For the page shown right after picking a race that starts with something shorter.
    public var pathTitle: String {
        if coach.isFinished { return "Next, recover and build" }
        return coach.activePlan.map { "First, the \($0.goal.shortName) plan" } ?? "First, build your base"
    }
    public var pathExplanation: [String] {
        let race = state.profile.goal?.shortName ?? "race"
        let first = coach.activePlan.map { "you're starting on the \($0.goal.shortName) plan" } ?? "you're starting with shorter runs"
        return ["Your goal is still the \(race). This isn't a mistake: \(first) on purpose, based on what you've run so far.",
                "The \(race) plan begins with long runs that could injure you without enough practice. Each step makes the next one safer."]
    }
    public var pathEnding: String { "The app moves you to the next plan as soon as you're ready. You don't need to change your goal." }

    /// What is still missing before the next plan can start.
    public var needs: [RaceCoach.Need] {
        guard state.profile.racePlan == nil || (coach.isFinished && !coach.hasFinishedGoal) else { return [] }
        let path = RaceCoach.path(to: state.profile.goal)
        let next = state.profile.racePlan.map { current in Array(path.drop { $0.goal != current }.dropFirst()) } ?? path
        return next.first.map(coach.needs) ?? []
    }
    public var needsTitle: String { "Before your next plan starts" }

    public var weeks: [WeekRow] {
        if state.profile.goal == .getFitter { return Self.vo2MaxWeeks(state, today: app.today) }
        guard let plan = coach.activePlan ?? goalPlan else { return [] }
        let isActive = coach.activePlan != nil
        return plan.weeks.enumerated().map { index, week in
            let note: String? = switch week.kind { case .build: nil; case .easier: "Easier week"; case .taper: "Easing off"; case .race: "Race week" }
            return WeekRow(id: index + 1, title: "long run \(GoalProgress.kilometers(week.long))",
                           detail: "Easy runs: \(week.easy.map(GoalProgress.kilometers).joined(separator: ", "))", note: note,
                           isNow: isActive && index == state.profile.raceWeek, isDone: isActive && index < state.profile.raceWeek)
        }
    }
    /// The VO2 max plan, marked with where this runner is.
    static func vo2MaxWeeks(_ state: RunnerState, today: Day) -> [WeekRow] {
        let coach = state.engine.planner.fitness(DayContext(today: today, profile: state.profile, log: state.log, history: state.history))
        let now = VO2MaxPlan.index(coach.currentWeek)
        return VO2MaxPlan.weeks.enumerated().map { index, week in
            let minutes = Int(week.hard)
            return WeekRow(id: index + 1, title: "\(week.repeats) x \(minutes) \(minutes == 1 ? "minute" : "minutes") strong",
                           detail: "Walk \(Int(week.easy)) min between. Longer easy run: \(Int(week.longerRun)) min", note: week.isEasier ? "Easier week" : nil,
                           isNow: coach.isActive && index == now, isDone: coach.isActive && index < now)
        }
    }

    public var weeksTitle: String {
        if state.profile.goal == .getFitter { return "The 12-week VO2 max plan" }
        guard let plan = coach.activePlan ?? goalPlan else { return "" }
        return coach.activePlan != nil && plan.goal != state.profile.goal ? "Your plan now: \(plan.goal.shortName)" : "The \(plan.goal.shortName) plan"
    }

    public var doctorNote: String? {
        if state.profile.goal == .getFitter { return "Talk to a doctor before hard sessions if you have a heart condition, a heart rhythm problem, diabetes or kidney disease, or if you're pregnant." }
        return state.profile.goal == .marathon ? "Talk to your doctor before you sign up for a marathon. Race day is far longer than any training run, so it carries more risk than a shorter race." : nil
    }

    public var personal: [String] {
        var lines: [String] = []
        if goalPlan != nil {
            let measured = state.history.workouts(.run, from: app.today.adding(-state.engine.settings.steadyDays), through: app.today).contains { ($0.kilometers ?? 0) >= 2 }
            let pace = Int((coach.pace * 60).rounded())
            let shown = "\(pace / 60):\(String(format: "%02d", pace % 60)) per km"
            lines.append(measured ? "Your recent runs average \(shown), so distances become minutes at your own pace." : "Until your Watch records some runs, distances use a gentle \(shown).")
            lines.append("No training run is more than 10 percent longer than your longest in the past 30 days. If you miss time, the plan shrinks to fit.")
        }
        if state.profile.goal == .getFitter {
            lines.append("A missed hard session waits for you. You never do two to catch up.")
            lines.append("After about two weeks off, the plan steps back two weeks. After four, it starts again gently.")
        }
        lines.append("Sleep, heart rate and how you feel decide whether today is a run day.")
        lines.append("Age and sex don't change the distances, because research doesn't support it. What you've recently run matters more.")
        if coach.moreRecovery { lines.append("More recovery is on: one fewer run a week, and an easier week more often.") }
        return lines
    }

    public var warnings: [WarningTip] { WarningTip.all(for: state.log.about?.answer) }

    public var sources: [Source] { state.profile.goal == .getFitter ? Source.vo2Max + Source.all : Source.all }
}
