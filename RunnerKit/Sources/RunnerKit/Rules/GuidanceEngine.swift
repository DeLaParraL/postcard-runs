import Foundation

/// Everything the rules look at for one day.
public struct DayContext: Sendable {
    public var today: Day
    public var profile: RunnerProfile
    public var log: TrainingLog
    public var history: HealthHistory

    public init(today: Day, profile: RunnerProfile, log: TrainingLog = .init(), history: HealthHistory = .init()) {
        self.today = today
        self.profile = profile
        self.log = log
        self.history = history
    }

    /// Runs from Health and from the log, because either can be missing.
    public var runDays: Set<Day> {
        Set(history.workouts.filter { $0.kind == .run }.map(\.day) + log.results.map(\.day))
    }

    public var daysSinceRun: Int? {
        runDays.filter { $0 < today }.max().map { today - $0 }
    }
}

public struct Guidance: Equatable, Sendable {
    /// Which row of the daily list decided. The raw value is the row's place in the list.
    public enum Rule: Int, Sendable {
        case getHelp = 1, unwell, alreadyDone, manySigns, someSigns, weekIsFull, repeatRun, nextRun
    }

    public var rule: Rule
    public var activity: Activity
    public var reason: String
    public var signs: [WarningSign]
    public var suggestsDoctor = false

    /// The runner can always choose to run instead, except when a doctor is needed.
    public var canChooseRun: Bool {
        switch activity {
        case .rest, .walk, .strength: true
        case .getHelp, .seeDoctor, .done, .run: false
        }
    }
}

/// Goes down one ordered list. The first rule that fits decides, so there is always exactly one answer.
public struct GuidanceEngine: Sendable {
    public var settings: GuidanceSettings
    public var planner: RunPlanner
    public var recovery: RecoveryReader

    public init(settings: GuidanceSettings = .init()) {
        self.settings = settings
        planner = RunPlanner(settings: settings)
        recovery = RecoveryReader(settings: settings)
    }

    public func guidance(for day: DayContext) -> Guidance {
        let signs = recovery.signs(day.history, log: day.log, today: day.today)
        let count = signs.reduce(0) { $0 + $1.weight }
        let checkIn = day.log.checkIns[day.today]
        let runIsOff = isRunOff(day)

        func answer(_ rule: Guidance.Rule, _ activity: Activity, _ reason: String) -> Guidance {
            Guidance(rule: rule, activity: activity, reason: reason, signs: signs)
        }

        // 1. Anything that needs a doctor comes before every other rule.
        if checkIn == .emergency {
            return answer(.getHelp, .getHelp, "Don't exercise. Call emergency services if this is happening now.")
        }
        if day.log.needsDoctor {
            return answer(.getHelp, .seeDoctor, "Your plan is on hold until a doctor says exercise is okay for you.")
        }
        // 2. Illness and pain
        if checkIn == .illness {
            return answer(.unwell, .rest, "Your body is using its energy to recover. The plan will wait.")
        }
        if checkIn == .pain {
            return answer(.unwell, .rest, "Pain that changes how you move needs rest. If it lasts, see a doctor or physical therapist.")
        }
        // 3. Already ran today
        if day.runDays.contains(day.today) {
            return answer(.alreadyDone, .done, "Nice work. Recovery is when your body adapts.")
        }
        // 4. Several signs
        if count >= settings.signsForRest || (count >= settings.signsForRestAfterRun && runIsOff) {
            var result = answer(.manySigns, .rest, "\(describe(signs)) Learn something small and still earn your stamp.")
            result.suggestsDoctor = isLowSpell(day)
            return result
        }
        // 5. Two signs, the day after a run, or a head cold
        if count >= settings.signsForWalk || runIsOff || checkIn == .headCold {
            let reason = if checkIn == .headCold {
                "Keep it gentle while you have a cold. The plan will wait."
            } else if count >= settings.signsForWalk {
                "\(describe(signs)) A walk keeps the habit going."
            } else {
                "You ran yesterday. A walk keeps the habit going while your legs recover."
            }
            var result = answer(.someSigns, .walk(minutes: 20...30), reason)
            result.suggestsDoctor = count >= settings.signsForWalk && isLowSpell(day)
            return result
        }
        // 6. The week's runs are done
        let weekStart = day.today.adding(-settings.weekLookbackDays)
        if day.runDays.filter({ $0 >= weekStart && $0 < day.today }).count >= settings.runsPerWeek(in: day.profile.stage) {
            let strengthDays = Set(day.history.workouts(.strength, from: weekStart, through: day.today.adding(-1)).map(\.day)).count
            return strengthDays >= settings.strengthDaysPerWeek
                ? answer(.weekIsFull, .walk(minutes: 20...30), "Your runs and strength work are done. An easy walk is plenty.")
                : answer(.weekIsFull, .strength(minutes: 15...20), "Your runs are done. Stronger legs support your running.")
        }
        // 7. Repeat rather than progress
        let since = day.daysSinceRun
        if let since {
            let run = planner.repeating(day.profile, log: day.log, history: day.history, daysSinceRun: since, today: day.today)
            if since >= settings.stepBackAfterDaysOff {
                return answer(.repeatRun, .run(run), "Welcome back. This run is a little easier, to ease you in.")
            }
            if since >= settings.repeatAfterDaysOff {
                return answer(.repeatRun, .run(run), "It has been \(since) days, so today repeats a run you know.")
            }
            if count > 0 {
                return answer(.repeatRun, .run(run), "\(describe(signs)) Repeating a run you know is still progress.")
            }
            if day.log.results.last?.feeling == .veryHard {
                return answer(.repeatRun, .run(run), "Your last run was tough. Repeating a run you know is still progress.")
            }
        }
        // 8. The next step
        let run = planner.next(day.profile, log: day.log, history: day.history, today: day.today)
        let reason = switch (since, count) {
        case (nil, _): "Your first run is mostly walking. Starting gently is how it sticks."
        case (_, _): run.style.isHard ? "You're rested, and you have the base for one harder run this week."
                                      : "You're rested and ready for the next step."
        }
        return answer(.nextRun, .run(run), reason)
    }

    private func isRunOff(_ day: DayContext) -> Bool {
        let yesterday = day.today.adding(-1)
        guard day.runDays.contains(yesterday) else { return false }
        if day.profile.stage < .build { return true }
        return day.log.results.contains { $0.day == yesterday && $0.run.style.isHard }
    }

    /// The days just before today were all held back by warning signs too.
    private func isLowSpell(_ day: DayContext) -> Bool {
        (1..<settings.lowSpellDays).allSatisfy { day.log.entries[day.today.adding(-$0)]?.heldBackBySigns == true }
    }

    func describe(_ signs: [WarningSign]) -> String {
        let parts = signs.map { sign in
            switch sign {
            case .restingHeartRate: "your resting heart rate is up"
            case .heartRateVariability: "your heart rate variability is low"
            case .sleep: "you slept badly"
            case .veryShortSleep: "you barely slept"
            case .checkIn: "you feel worn out"
            }
        }
        guard let first = parts.first else { return "" }
        let sentence = parts.count == 1 ? first : parts.dropLast().joined(separator: ", ") + " and " + parts.last!
        return sentence.prefix(1).uppercased() + sentence.dropFirst() + "."
    }
}
