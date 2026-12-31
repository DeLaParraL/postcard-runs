import Foundation

extension PlannedRun {
    /// Minutes between the two walks.
    var mainMinutes: Double { segments.reduce(0) { $0 + $1.minutes } }

    /// The first part of the run, up to this many minutes. Repeats are kept whole where they fit.
    func trimmedBlocks(to budget: Double) -> [Block] {
        var left = budget, result: [Block] = []
        for block in blocks {
            let length = block.segments.reduce(0) { $0 + $1.minutes }
            let times = length > 0 ? min(block.times, Int((left + 0.0001) / length)) : 0
            if times > 0 {
                result.append(Block(block.segments, times: times))
                left -= Double(times) * length
            }
            if times == block.times { continue }
            var rest: [Segment] = []
            for segment in block.segments where left >= 1 {
                // A strong part cut short isn't the same exercise, so it is dropped instead.
                if segment.kind == .quick, segment.minutes > left { break }
                rest.append(Segment(segment.kind, min(segment.minutes, left)))
                left -= rest.last!.minutes
            }
            while rest.last?.kind == .walk { rest.removeLast() }
            if !rest.isEmpty { result.append(Block(rest)) }
            break
        }
        return result
    }

    /// Fits the outing into this many minutes. The walks at each end stay, and the middle gets shorter.
    func shorter(total: Int) -> PlannedRun {
        let total = Double(total)
        if style == .faster {
            let kept = trimmedBlocks(to: total - warmup - CoolDown.minutes(after: 0, style: .faster))
            let strong = kept.reduce(0) { $0 + $1.times * $1.segments.filter { $0.kind == .quick }.count }
            if strong >= 2 { return PlannedRun(name: "Shorter strong run", style: .faster, warmup: warmup, blocks: kept) }
            let (main, cooldown) = CoolDown.split(total: total, warmup: warmup, style: .easy)
            return PlannedRun(name: "Shorter easy run", warmup: warmup, blocks: [Block([Segment(.run, main)])], cooldown: cooldown)
        }
        let (main, cooldown) = CoolDown.split(total: total, warmup: warmup, style: .easy)
        return PlannedRun(name: hasWalkBreaks ? "Shorter run and walk" : "Shorter easy run", warmup: warmup, blocks: trimmedBlocks(to: main), cooldown: cooldown)
    }

    /// Half of an easy run, to do twice in one day. Nil when the halves would be too short to be worth it.
    func half(minimum: Double) -> PlannedRun? {
        guard style == .easy, !segments.contains(where: { $0.kind == .quick }) else { return nil }
        let blocks = trimmedBlocks(to: max((mainMinutes / 2).rounded(.up), minimum))
        guard mainMinutes >= minimum * 2, !blocks.isEmpty else { return nil }
        return PlannedRun(name: hasWalkBreaks ? "Half a run and walk" : "Half an easy run", warmup: warmup, blocks: blocks)
    }

    /// Never longer than the run it replaces. The number and length of the fast parts are guesses.
    func turned(into variety: RunVariety) -> PlannedRun {
        var run = self
        run.name = variety.name
        switch variety {
        case .pickups:
            run.blocks = [Block([Segment(.run, max(mainMinutes.rounded(.down) - 5, 5))]), Block([Segment(.quick, 0.25), Segment(.run, 1)], times: 4)]
        case .play, .hills:
            run.style = .faster
            run.cooldown = CoolDown.minutes(after: 0, style: .faster)
            run.blocks = variety == .play
                ? [Block([Segment(.run, max(mainMinutes.rounded(.down) - 5, 15))])]
                : [Block([Segment(.run, 10)]), Block([Segment(.quick, 0.5), Segment(.walk, 1.5)], times: 5), Block([Segment(.run, 5)])]
        }
        return run
    }
}

/// Changing today's run. The plan keeps its place, so a changed session comes back next time.
extension RunnerState {
    /// Runs recorded today that are long enough to count.
    func runsRecorded(on today: Day) -> [WorkoutRecord] {
        history.workouts(.run, from: today, through: today).filter { $0.minutes >= WorkoutRecord.shortestRun }
    }

    /// True after the first half of a split run, until the runner says they are finished.
    public func isBetweenHalves(today: Day) -> Bool {
        log.changes?[today] == .split && runsRecorded(on: today).count == 1 && !log.results.contains { $0.day == today }
    }

    /// Today's run before any change, while it can still be changed. A race never can.
    func changeableRun(today: Day) -> PlannedRun? {
        guard !profile.hasStamp(on: today), runsRecorded(on: today).isEmpty, !log.results.contains(where: { $0.day == today }),
              case .run(let run) = engine.guidance(for: DayContext(today: today, profile: profile, log: log, history: history)).activity,
              run.race?.isRace != true else { return nil }
        return run
    }

    /// Lengths to offer someone short on time.
    public func shorterOptions(today: Day) -> [Int] {
        guard let run = changeableRun(today: today) else { return [] }
        return [15, 20, 30, 45, 60].filter { $0 <= run.totalMinutes - 5 }
    }

    func activity(_ change: RunChange, instead run: PlannedRun) -> Activity? {
        let settings = engine.settings
        var new: PlannedRun
        switch change {
        case .walk: return .walk(minutes: 20...30)
        case .shorter(let total):
            guard total < run.totalMinutes else { return nil }
            new = run.shorter(total: total)
        case .easier:
            let gentle = engine.planner.gentler(profile)
            if gentle.mainMinutes <= run.mainMinutes * 0.8 { new = gentle } else {
                new = PlannedRun(name: "Easier run", blocks: run.style == .faster ? [Block([Segment(.run, (run.mainMinutes * 0.8).rounded(.down))])]
                                                                                 : run.trimmedBlocks(to: (run.mainMinutes * 0.7).rounded(.down)))
            }
        case .split:
            guard let half = run.half(minimum: settings.shortestHalf) else { return nil }
            new = half
        case .new(let variety): new = run.turned(into: variety)
        }
        new.change = change
        return .run(new)
    }

    /// Puts the runner's change on top of the day's guidance. Illness, pain and rest always win over it.
    func applyingChange(to guidance: Guidance, today: Day) -> Guidance {
        guard let change = log.changes?[today], !log.results.contains(where: { $0.day == today }) else { return guidance }
        var changed = guidance
        changed.change = change
        if guidance.rule == .alreadyDone, isBetweenHalves(today: today), let half = log.entries[today]?.run {
            changed.activity = .run(half)
            changed.reason = "One half is done. Do the other later today, or call it a day now. Both are fine."
            return changed
        }
        guard case .run(let run) = guidance.activity, run.race?.isRace != true, let activity = activity(change, instead: run) else { return guidance }
        changed.activity = activity
        changed.reason = switch change {
        case .shorter: "A short run still counts. Your plan keeps its place, and this session comes back next time."
        case .easier: "Easing off when your legs are heavy is good training. This session comes back next time."
        case .walk: "A walk keeps the habit going. Your run comes back next time."
        case .split: "Two short runs instead of one long one. Leave a few hours between them if you can."
        case .new(let variety): variety.summary
        }
        return changed
    }

    /// Nil goes back to the planned run.
    @discardableResult public mutating func changeRun(_ change: RunChange?, today: Day) -> Bool {
        guard let run = changeableRun(today: today) else { return false }
        if let change {
            if case .new(let variety) = change, !varieties(today: today).contains(variety) { return false }
            guard activity(change, instead: run) != nil else { return false }
        }
        var changes = log.changes ?? [:]
        changes[today] = change
        log.changes = changes
        return true
    }

    // MARK: New kinds of runs

    public var canRunThirty: Bool { record.longestNonstop() >= engine.settings.numbersAppearAtMinutes }

    /// The new kinds that fit today. One a week, always in place of an easy run.
    public func varieties(today: Day) -> [RunVariety] {
        let settings = engine.settings
        guard profile.stage > .runWalk, record.longestNonstop(from: today.adding(-30), through: today.adding(-1)) >= settings.numbersAppearAtMinutes,
              log.usesTreadmill != true, profile.race.map({ $0.day - today > 14 || $0.day < today }) ?? true,
              let run = changeableRun(today: today), run.style == .easy, !run.hasWalkBreaks, run.mainMinutes >= 25,
              engine.guidance(for: DayContext(today: today, profile: profile, log: log, history: history)).rule == .nextRun else { return [] }
        let week = log.results.filter { $0.day < today && today - $0.day <= settings.weekLookbackDays }
        if week.contains(where: { if case .new = $0.run.change { true } else { false } }) { return [] }
        // One hard session a week is enough, and some plans already bring their own.
        let hasHard = week.contains { $0.run.style.isHard } || run.race != nil
            || engine.planner.fitness(DayContext(today: today, profile: profile, log: log, history: history)).isActive || log.moreRecovery == true
        return hasHard ? [.pickups] : RunVariety.allCases
    }
}
