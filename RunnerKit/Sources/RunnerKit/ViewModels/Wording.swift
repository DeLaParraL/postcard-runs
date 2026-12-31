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
        case .run(let run) where run.race?.isRace == true: "Good luck out there"
        case .run: "Good day to run"
        }
    }

    static func snapshot(_ guidance: Guidance, state: RunnerState, today: Day) -> TodaySnapshot {
        let stamped = state.profile.hasStamp(on: today)
        // On the day a postcard is finished, show five full stamps instead of an empty card.
        let filled = stamped && state.profile.stampsOnCard == 0 ? RunnerProfile.stampsPerPostcard : state.profile.stampsOnCard
        var title: String, detail: String, run: PlannedRun?
        switch guidance.activity {
        case .run(let planned) where planned.isRealRace: (title, detail, run) = ("Race day", GoalProgress.kilometers(planned.race?.kilometers ?? 0), planned)
        case .run(let planned): (title, detail, run) = (verb(planned), "\(planned.totalMinutes) minutes", planned)
        case .walk(let minutes): (title, detail) = ("Easy walk", "\(minutes.lowerBound) minutes, or a lesson")
        case .strength(let minutes): (title, detail) = ("Strength", "\(minutes.lowerBound) minutes, or a lesson")
        case .rest: (title, detail) = ("Rest today", "Tap to collect your stamp")
        case .done: (title, detail) = ("Done for today", "Recovery is part of it")
        // A widget can be seen by anyone, so it doesn't mention a health concern.
        case .getHelp, .seeDoctor: (title, detail) = ("Your plan is paused", "Open the iPhone app")
        }
        let isPaused = [.getHelp, .seeDoctor].contains(guidance.activity.kind)
        let isResting = !isPaused && state.profile.stamp(on: today)?.source == .rest
        if stamped, !isPaused { (title, detail, run) = ("Done for today", "Recovery is part of it", nil) }
        if isResting { (title, detail) = ("Resting today", "See you tomorrow") }
        if state.log.stretched == today { run?.skipsMoves = true }
        var snapshot = TodaySnapshot(day: today, title: title, detail: detail, kind: isResting ? .rest : guidance.activity.kind, run: run, stamps: filled, isDone: stamped, earned: state.profile.newestStamps(filled),
                                     onTreadmill: run.map { state.log.onTreadmill($0) } == true ? true : nil)
        if run != nil { snapshot.watch = watchGuide(state.zoneStatus(today: today)) }
        return snapshot
    }

    private static func watchGuide(_ status: HeartZonesViewModel.Status) -> WatchGuide? {
        switch status {
        case .needsHealth: nil
        case .ready(let zones): WatchGuide(edges: zones.edges)
        case .byFeel: WatchGuide()
        case .ask: WatchGuide(hint: "Want zone colors? On your iPhone, open How it should feel.")
        case .needsBirthYear: WatchGuide(hint: "For zone colors, add your birth year in the iPhone app's settings.")
        case .needsReadings: WatchGuide(hint: "Zone colors start once your Watch has a week of resting heart rates.")
        }
    }

    private static func verb(_ run: PlannedRun) -> String {
        if run.race?.isRace == true { return "Race day" }
        if case .new(let variety) = run.change { return variety.name }
        if run.style == .faster { return "Strong repeats" }
        if run.hasWalkBreaks { return "Run and walk" }
        return switch run.style { case .easy: "Run easy"; case .faster: "Strong repeats"; case .longer: run.race == nil && run.fitness == nil ? "Run a little longer" : "Run long" }
    }

    static func minutes(_ value: Double) -> String {
        let whole = Int(value.rounded(.down))
        return "\(whole) \(whole == 1 ? "minute" : "minutes")"
    }

    /// "7:30", for minutes per kilometer.
    static func pace(_ value: Double) -> String {
        let seconds = Int((value * 60).rounded())
        return "\(seconds / 60):\(String(format: "%02d", seconds % 60))"
    }

    /// "50 min" or "2 h 10 min"
    static func duration(_ minutes: Int) -> String {
        if minutes < 60 { return "\(minutes) min" }
        return minutes % 60 == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(minutes % 60) min"
    }

    static func hours(_ value: Double) -> String {
        let total = Int((value * 60).rounded())
        return "\(total / 60)h \(total % 60)m"
    }
}
