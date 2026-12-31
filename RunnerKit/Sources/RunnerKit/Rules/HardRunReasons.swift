import Foundation

/// Something that may have made a run feel hard. Always a likely reason, never a diagnosis.
public enum HardRunReason: Equatable, Sendable {
    /// How hot it felt, in Fahrenheit.
    case heat(feelsLike: Double)
    /// Hours asleep, or nil when the runner only said the night was short.
    case shortSleep(hours: Double?)
    case ranDayBefore
    case activeDayBefore(minutes: Double, usual: Double)
    /// Minutes of running in the seven days up to this run, against a usual week.
    case bigWeek(minutes: Double, usual: Double)
    case raisedRestingHeartRate(rate: Double, usual: Double)
    case headCold
    case hardByDesign
    case backAfterBreak(days: Int)
}

extension RunnerState {
    /// Looks at heat, sleep and the days before one run. Most likely reasons come first.
    /// It never knows about hills, stress or food, so the screen has to say so.
    public func hardRunReasons(on day: Day, conditions: Conditions?) -> [HardRunReason] {
        let settings = engine.settings
        var reasons: [HardRunReason] = []
        if let feels = conditions?.feelsLike, HeatAdvisor(settings: settings).level(feels) >= .warm { reasons.append(.heat(feelsLike: feels)) }
        if log.checkIns[day] == .headCold { reasons.append(.headCold) }
        if let hours = history.sleepHours[day] {
            if hours <= settings.shortSleepHours { reasons.append(.shortSleep(hours: hours)) }
        } else if log.sleptEnough[day] == false {
            reasons.append(.shortSleep(hours: nil))
        }
        if let load = recentLoad(before: day) { reasons.append(load) }
        if let usual = engine.recovery.usualRestingHeartRate(history, today: day), let rate = history.restingHeartRate[day.adding(-1)],
           rate >= usual + settings.restingHeartRateRise {
            reasons.append(.raisedRestingHeartRate(rate: rate, usual: usual))
        }
        if log.results.first(where: { $0.day == day })?.run.style == .faster { reasons.append(.hardByDesign) }
        if let last = runDays(before: day).max(), day - last >= settings.repeatAfterDaysOff { reasons.append(.backAfterBreak(days: day - last)) }
        return Array(reasons.prefix(3))
    }

    private func runDays(before day: Day) -> Set<Day> {
        Set((history.workouts.filter { $0.kind == .run }.map(\.day) + log.results.map(\.day)).filter { $0 < day })
    }

    /// The clearest sign of tired legs, or nil.
    private func recentLoad(before day: Day) -> HardRunReason? {
        let settings = engine.settings, yesterday = day.adding(-1)
        if runDays(before: day).contains(yesterday) { return .ranDayBefore }

        let usualDays = (2...(settings.usualWindowDays + 1)).compactMap { history.activeMinutes[day.adding(-$0)] }
        if usualDays.count >= settings.minimumDaysForUsual, let usual = Statistics.median(usualDays), let minutes = history.activeMinutes[yesterday],
           minutes >= settings.activeDayMinutes, minutes >= usual * settings.activeDayIncrease {
            return .activeDayBefore(minutes: minutes, usual: usual)
        }

        func ran(from first: Int, through last: Int) -> Double {
            history.workouts(.run, from: day.adding(-first), through: day.adding(-last)).reduce(0) { $0 + $1.minutes }
        }
        let weeks = (1...4).map { ran(from: $0 * 7 + 6, through: $0 * 7) }
        // Three weeks with runs, so a new runner's first full week isn't called a big one.
        guard weeks.filter({ $0 > 0 }).count >= 3, let usual = Statistics.mean(weeks) else { return nil }
        let week = ran(from: 6, through: 0)
        return week >= usual * settings.bigWeekIncrease ? .bigWeek(minutes: week, usual: usual) : nil
    }
}
