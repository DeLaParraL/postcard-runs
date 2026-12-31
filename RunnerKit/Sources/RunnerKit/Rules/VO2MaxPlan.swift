import Foundation

/// Marks a run as part of the VO2 max plan, so finishing the hard one can move the plan on.
public struct FitnessStep: Codable, Hashable, Sendable {
    /// Weeks finished before this one. It keeps counting after the plan's twelve weeks.
    public var week: Int
    public var isHard: Bool
}

/// Twelve weeks for a runner in the Build stage: one hard session, one longer easy run and one easy run a week.
/// The 4 x 4 minutes near the end comes from research. The steps up to it are a guess.
public struct VO2MaxPlan: Sendable {
    public struct Week: Equatable, Sendable {
        public var repeats: Int
        public var hard: Double
        public var easy: Double
        public var longerRun: Double
        public var isEasier: Bool

        init(_ repeats: Int, _ hard: Double, _ easy: Double, longer: Double, easier: Bool = false) {
            self.repeats = repeats
            self.hard = hard
            self.easy = easy
            longerRun = longer
            isEasier = easier
        }

        /// The hard session. The easy parts are planned as walks, and nothing follows the last repeat but the cool-down.
        func session(week: Int) -> PlannedRun {
            var run = PlannedRun(name: "\(repeats) x \(Int(hard)) min strong", style: .faster, blocks: [
                Block([Segment(.run, 5)]),
                Block([Segment(.quick, hard), Segment(.walk, easy)], times: repeats - 1),
                Block([Segment(.quick, hard)]),
            ])
            run.fitness = FitnessStep(week: week, isHard: true)
            return run
        }
    }

    public static let weeks = [
        Week(6, 1, 2, longer: 30), Week(8, 1, 2, longer: 33), Week(5, 2, 2, longer: 36), Week(4, 1, 2, longer: 30, easier: true),
        Week(6, 2, 2, longer: 36), Week(4, 3, 3, longer: 39), Week(5, 3, 3, longer: 42), Week(3, 2, 2, longer: 33, easier: true),
        Week(3, 4, 3, longer: 42), Week(4, 4, 3, longer: 45), Week(4, 4, 3, longer: 45), Week(2, 4, 3, longer: 30, easier: true),
    ]

    /// After week 12 the last four weeks go around again, which keeps the fitness that was built.
    public static func index(_ week: Int) -> Int {
        week < weeks.count ? max(week, 0) : weeks.count - 4 + (week - weeks.count) % 4
    }
}

/// Fits the VO2 max plan to one runner. Everything comes from the days they ran, so a break is never missed.
public struct FitnessCoach: Sendable {
    var day: DayContext
    var settings: GuidanceSettings

    public var isActive: Bool { day.profile.goal == .getFitter && day.profile.stage == .build }

    /// The last hard session, finished or not, because both need recovery.
    private var lastHard: Day? {
        (day.log.results.filter { $0.run.style == .faster && $0.day < day.today }.map(\.day) + [day.profile.lastHardRun].compactMap { $0 }).max()
    }

    /// Breaks in running since the last hard session, with the day running started again. The current one ends today.
    private var breaks: [(length: Int, end: Day)] {
        let from = lastHard ?? day.today.adding(-settings.steadyDays)
        let days = day.runDays.filter { $0 >= from && $0 < day.today }.sorted() + [day.today]
        return zip(days, days.dropFirst()).map { ($1 - $0, $1) }
    }

    /// Weeks finished, after stepping back for time off.
    public var weeksDone: Int {
        let done = day.profile.fitnessWeek
        let longest = breaks.map(\.length).max() ?? 0
        if longest >= settings.restartAfterDaysOff { return 0 }
        let sinceHard = lastHard.map { day.today - $0 } ?? 0
        return longest >= settings.stepBackAfterDaysOff || sinceHard >= settings.restartAfterDaysOff ? max(0, done - 2) : done
    }

    /// The week the runner is in. A week starts with its hard session and lasts until the next one is due.
    public var currentWeek: Int {
        if let last = day.profile.lastHardRun, day.today - last < settings.daysBetweenHardRuns { return max(0, weeksDone - 1) }
        return weeksDone
    }

    /// After a long break, two weeks of easy running come first.
    var isEasingBack: Bool {
        breaks.contains { $0.length >= settings.restartAfterDaysOff && day.today - $0.end < settings.easyDaysAfterBreak }
    }

    /// `limit` is the longest run allowed today, and `usual` is this runner's normal easy run.
    func next(limit: Double, usual: Double) -> PlannedRun {
        let easy = RunPlanner.easy(min(max(settings.planEasyMinutes, day.log.easyTarget ?? 0), limit))
        if isEasingBack { return easy }
        // A missed hard session simply waits, so there are never two to catch up.
        if lastHard.map({ day.today - $0 >= settings.daysBetweenHardRuns }) ?? true {
            return VO2MaxPlan.weeks[VO2MaxPlan.index(weeksDone)].session(week: weeksDone)
        }
        let since = day.log.results.filter { $0.day > lastHard! && $0.day < day.today }
        let needsEasy = day.log.moreRecovery != true && !since.contains { !$0.run.style.isHard }
        if needsEasy || since.contains(where: { $0.run.style == .longer }) { return easy }
        let week = VO2MaxPlan.weeks[VO2MaxPlan.index(currentWeek)]
        // Someone who already runs longer than the plan keeps their usual length, or three quarters of it in an easier week.
        let minutes = min(max(week.longerRun, usual * (week.isEasier ? 0.75 : 1)), limit).rounded(.down)
        var run = PlannedRun(name: "Longer easy run", style: .longer, blocks: [Block([Segment(.run, minutes)])])
        run.fitness = FitnessStep(week: currentWeek, isHard: false)
        return run
    }
}
