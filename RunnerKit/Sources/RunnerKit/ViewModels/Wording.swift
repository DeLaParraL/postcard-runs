import Foundation

/// The words for a day's guidance, shared by the iPhone, the widget and the Watch.
enum Wording {
    static func title(_ activity: Activity) -> String {
        switch activity {
        case .getHelp: "Stop and get medical help"
        case .seeDoctor: "Check with a doctor first"
        case .rest: "Rest today"
        case .done: "Done for today"
        case .walk(let minutes): "Walk easy for \(minutes.lowerBound) minutes"
        case .strength(let minutes): "Get stronger in \(minutes.lowerBound) minutes"
        case .run(let run) where run.race?.isRace == true: "Race day"
        case .run(let run): "\(verb(run)) for \(run.totalMinutes) minutes"
        }
    }

    static func kicker(_ activity: Activity) -> String {
        switch activity {
        case .getHelp: "This comes first"
        case .seeDoctor: "Your plan is on hold"
        case .rest: "Your body needs a break"
        case .done: "Nice work"
        case .walk: "Good day for a walk"
        case .strength: "Your runs are done"
        case .run: "Good day to run"
        }
    }

    static func snapshot(_ guidance: Guidance, state: RunnerState, today: Day) -> TodaySnapshot {
        let stamped = state.profile.hasStamp(on: today)
        // On the day a postcard is finished, show five full stamps instead of an empty card.
        let filled = stamped && state.profile.stampsOnCard == 0 ? RunnerProfile.stampsPerPostcard : state.profile.stampsOnCard
        var title: String, detail: String, run: PlannedRun?
        switch guidance.activity {
        case .run(let planned): (title, detail, run) = (verb(planned), "\(planned.totalMinutes) minutes", planned)
        case .walk(let minutes): (title, detail) = ("Easy walk", "\(minutes.lowerBound) minutes, or a lesson")
        case .strength(let minutes): (title, detail) = ("Strength", "\(minutes.lowerBound) minutes, or a lesson")
        case .rest: (title, detail) = ("Rest and learn", "Your lesson is on your iPhone")
        case .done: (title, detail) = ("Done for today", "Recovery is part of it")
        // A widget can be seen by anyone, so it doesn't mention a health concern.
        case .getHelp, .seeDoctor: (title, detail) = ("Your plan is paused", "Open the iPhone app")
        }
        if stamped { (title, detail, run) = ("Done for today", "Recovery is part of it", nil) }
        return TodaySnapshot(day: today, title: title, detail: detail, kind: guidance.activity.kind, run: run, stamps: filled, isDone: stamped)
    }

    private static func verb(_ run: PlannedRun) -> String {
        if run.hasWalkBreaks { return "Run and walk" }
        return switch run.style { case .easy: "Run easy"; case .faster: "Run with fast bursts"; case .longer: run.race == nil ? "Run a little longer" : "Run long" }
    }

    static func minutes(_ value: Double) -> String {
        let whole = Int(value.rounded(.down))
        return "\(whole) \(whole == 1 ? "minute" : "minutes")"
    }

    static func hours(_ value: Double) -> String {
        let total = Int((value * 60).rounded())
        return "\(total / 60)h \(total % 60)m"
    }
}
