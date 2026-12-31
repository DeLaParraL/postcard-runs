import Foundation

/// A small step the app offers when several runs in a row felt easy. The runner decides.
public enum StepUp: Equatable, Sendable {
    /// Do this week's session once more instead of repeating it, then move on.
    case moveOnSooner
    /// Easy runs grow to this many minutes.
    case longerEasy(minutes: Int, from: Int)

    public var text: String {
        switch self {
        case .moveOnSooner: "Your last three runs felt easy. Want to do this session once, and then move on to the next one instead of repeating it?"
        case .longerEasy(let minutes, let from): "Your last three runs felt easy. Want your easy runs to go from \(from) to \(minutes) minutes?"
        }
    }
}

extension RunnerState {
    public func stepUpOffer(today: Day) -> StepUp? {
        let settings = engine.settings, planner = engine.planner
        let last = log.results.suffix(settings.easyRunsForStepUp)
        guard last.count == settings.easyRunsForStepUp, log.changes?[today] == nil, log.moreRecovery != true, profile.race == nil,
              last.allSatisfy({ $0.feeling == .easy && $0.finishedEveryPart && $0.run.change?.isLighter != true && $0.run.race?.isRace != true }),
              last.first!.day >= (log.stepUpAnswered ?? Day(number: .min)), today - last.last!.day <= settings.repeatAfterDaysOff,
              !log.checkIns.contains(where: { $0.key > today.adding(-14) && CheckIn.problems.contains($0.value) }) else { return nil }
        let context = DayContext(today: today, profile: profile, log: log, history: history)
        // Only on a day with no warning signs at all, and before the run has been done.
        let guidance = engine.guidance(for: context)
        guard guidance.rule == .nextRun, guidance.signs.isEmpty, !profile.hasStamp(on: today), case .run = guidance.activity else { return nil }

        if profile.stage == .runWalk {
            let plan = RunPlanner.runWalkPlan, place = profile.planPosition
            return plan.indices.contains(place + 1) && plan[place] == plan[place + 1] ? .moveOnSooner : nil
        }
        // Race plans already grow every week, as fast as is safe.
        let coach = planner.coach(profile, log: log, history: history, today: today)
        if coach.activePlan != nil, !coach.isFinished { return nil }
        let current = planner.easyLength(context)
        let next = min((current * settings.longestRunIncrease + 0.0001).rounded(.down), planner.limit(log: log, history: history, today: today), settings.longestEasyRun)
        return next > current ? .longerEasy(minutes: Int(next), from: Int(current)) : nil
    }

    public mutating func answerStepUp(_ accepts: Bool, today: Day) {
        guard let offer = stepUpOffer(today: today) else { return }
        log.stepUpAnswered = today
        guard accepts else { return }
        switch offer {
        case .moveOnSooner: log.skipsRepeats = true
        case .longerEasy(let minutes, _): log.easyTarget = Double(minutes)
        }
    }

    /// Where the run and walk plan goes after a finished session.
    func nextPosition(feeling: RunFeeling) -> Int {
        let plan = RunPlanner.runWalkPlan, place = profile.planPosition
        guard log.skipsRepeats == true, feeling != .veryHard, plan.indices.contains(place) else { return place + 1 }
        return plan[place...].firstIndex { $0 != plan[place] } ?? plan.count
    }
}
