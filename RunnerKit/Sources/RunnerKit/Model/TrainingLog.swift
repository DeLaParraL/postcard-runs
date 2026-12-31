import Foundation

public struct RunResult: Codable, Hashable, Sendable {
    public var day: Day
    public var run: PlannedRun
    public var finishedEveryPart: Bool
    public var feeling: RunFeeling
    public var kilometers: Double?

    public init(day: Day, run: PlannedRun, finishedEveryPart: Bool, feeling: RunFeeling, kilometers: Double? = nil) {
        self.day = day
        self.run = run
        self.finishedEveryPart = finishedEveryPart
        self.feeling = feeling
        self.kilometers = kilometers
    }

    /// Minutes run without stopping. Only a finished run counts, because
    /// the app can't know which part was cut short.
    public var nonstopMinutes: Double { finishedEveryPart && !run.mayIncludeWalks ? run.longestNonstop : 0 }
}

/// What the app suggested on a day, kept so a later refresh can't change what earns the stamp.
public struct DayEntry: Codable, Equatable, Sendable {
    public var suggested: Activity.Kind
    public var run: PlannedRun?
    public var movesPlanForward = false
    public var heldBackBySigns = false

    public init(suggested: Activity.Kind, run: PlannedRun? = nil, movesPlanForward: Bool = false, heldBackBySigns: Bool = false) {
        self.suggested = suggested
        self.run = run
        self.movesPlanForward = movesPlanForward
        self.heldBackBySigns = heldBackBySigns
    }
}

/// Personal answers and run results. This stays on the iPhone and is never synced.
public struct TrainingLog: Codable, Equatable, Sendable {
    public var checkIns: [Day: CheckIn] = [:]
    /// The answer to "Did you sleep more than 6 hours?" when Health has no sleep data.
    public var sleptEnough: [Day: Bool] = [:]
    public var entries: [Day: DayEntry] = [:]
    public var results: [RunResult] = []
    /// True from an answer that needs a doctor until the runner confirms they are cleared.
    public var needsDoctor = false
    public var finishedScreening = false
    // Each of these is nil until answered, and in files saved before the question existed.
    public var about: AboutRunner?
    /// Days the runner tapped that they are resting.
    public var restDays: [Day]?
    /// The last day of an easier week the runner asked for.
    public var easierUntil: Day?
    /// When the runner last answered a supportive message, so it stays rare.
    public var supportAnswered: Day?
    /// One fewer run a week, and an easier week every third week.
    public var moreRecovery: Bool?
    /// False when the runner chose to use the app without Apple Health.
    public var usesHealth: Bool?
    public var choseStartingPoint: Bool?
    /// True once the runner lets the app draw postcards from their routes.
    public var usesRoutes: Bool?
    /// True hides heart rate zones, and nil means the runner hasn't been asked. It hints at health, so it stays here.
    public var goesByFeel: Bool?
    /// Running shoes and the runs in them. The distances come from Health, so they stay here too.
    public var shoes: ShoeRack?
    /// True once the runner lets the app get the forecast for where they are.
    public var usesWeather: Bool?
    /// The last choice between a treadmill and outdoors. Nil means outdoors.
    public var usesTreadmill: Bool?
    /// What the runner changed about each day's run.
    public var changes: [Day: RunChange]?
    /// When the runner last answered an offer to step up. The next one needs new easy runs.
    public var stepUpAnswered: Day?
    /// Finish the current run and walk session once, then move on.
    public var skipsRepeats: Bool?
    /// The length of an easy run after stepping up.
    public var easyTarget: Double?
    /// The last day the runner did the stretches on the iPhone.
    public var stretched: Day?
    /// Days with a guided strength routine.
    public var strengthDays: [Day]?

    public init() {}

    /// Races are always outdoors, whatever the last choice was.
    public func onTreadmill(_ run: PlannedRun) -> Bool { usesTreadmill == true && run.race?.isRace != true }
}
