/// Why the app thinks progress may feel slow. It only looks at running, and never guesses how someone feels.
public enum SupportReason: Equatable, Sendable { case toughRuns, longGap, plateau }

extension RunnerState {
    /// A rare, kind message. It stays quiet after an answer, while the runner is unwell, and after a race.
    public func supportReason(today: Day) -> SupportReason? {
        let settings = engine.settings
        if let answered = log.supportAnswered, today - answered < settings.supportQuietDays { return nil }
        if isEasierWeek(today: today) || log.needsDoctor { return nil }
        let recentProblem = log.checkIns.contains { $0.key > today.adding(-settings.gapDays) && [.illness, .pain, .emergency].contains($0.value) }
        // Only runs made with the app count, so nobody is greeted with this on their first day.
        guard !recentProblem, let last = log.results.last else { return nil }

        let runDays = DayContext(today: today, profile: profile, log: log, history: history).runDays
        let sinceRun = today - (runDays.max() ?? last.day)
        if sinceRun >= (last.run.race?.isRace == true ? settings.gapDaysAfterRace : settings.gapDays) { return .longGap }

        let latest = log.results.suffix(settings.toughRunsInARow)
        if latest.count == settings.toughRunsInARow, latest.allSatisfy({ !$0.finishedEveryPart || $0.feeling == .veryHard }),
           today - latest.first!.day <= settings.supportQuietDays { return .toughRuns }

        let start = today.adding(-settings.plateauDays)
        let before = record.longestNonstop(from: start.adding(-settings.plateauDays), through: start.adding(-1))
        if before > 0, runDays.filter({ $0 >= start }).count >= settings.plateauRuns,
           record.longestNonstop(from: start, through: today) <= before { return .plateau }
        return nil
    }

    public func isEasierWeek(today: Day) -> Bool { log.easierUntil.map { today <= $0 } ?? false }

    /// Seven gentler days. The plan keeps its place and picks up afterward.
    public mutating func startEasierWeek(today: Day) {
        log.easierUntil = today.adding(6)
        log.supportAnswered = today
        // The race week starts again after the break, instead of jumping to its long run.
        if profile.racePlan != nil, !engine.planner.coach(profile, log: log, history: history, today: today).isFinished {
            profile.raceWeekStarted = today.adding(7)
        }
    }
}
