import Foundation
import Observation

/// The race page: a countdown, whether training fits, a packing list and a pacing plan.
@MainActor @Observable
public final class RaceViewModel {
    public struct PaceRow: Identifiable, Equatable, Sendable {
        public var id: String { name }
        public var name: String
        public var distance: String
        public var advice: String
        public var pace: String?
    }

    private let app: AppModel
    public init(app: AppModel) { self.app = app }

    private var state: RunnerState { app.state }
    private var coach: RaceCoach { state.engine.planner.coach(state.profile, log: state.log, history: state.history, today: app.today) }

    public var race: Race? { state.profile.race }
    public var daysLeft: Int { race.map { $0.daysLeft(from: app.today) } ?? 0 }
    public var isToday: Bool { race != nil && daysLeft == 0 }
    /// The race is over and the app hasn't heard how it went.
    public var asksHowItWent: Bool { race != nil && daysLeft < 0 }

    // MARK: Countdown

    public var countdown: String {
        switch daysLeft {
        case 0: "Race day"
        case 1: "Tomorrow"
        case ..<0: "How did it go?"
        default: "\(daysLeft) days to go"
        }
    }
    public var subtitle: String { race.map { "\($0.name), \($0.day.longText)" } ?? "" }

    /// The line on Today. Close to the race it sits near the top of the screen.
    public var todayLine: String? {
        guard let race else { return nil }
        return switch daysLeft {
        case 0: "\(race.name) is today"
        case 1: "\(race.name) is tomorrow"
        case ..<0: "How did \(race.name) go?"
        default: "\(daysLeft) days to \(race.name)"
        }
    }
    public var todayLink: String {
        if asksHowItWent { return "Tell the app" }
        if isToday { return "See your pacing plan" }
        return daysLeft <= 7 && packedCount < packing.count ? "Pack your bag" : "Get ready"
    }
    public var isClose: Bool { race != nil && daysLeft <= 14 }

    /// What matters most at this point.
    public var focus: String {
        guard let race else { return "" }
        let isLong = expectedMinutes > 60
        return switch daysLeft {
        case 0: "You've done the work. Get there early, start slowly and enjoy it."
        case 1: "Rest your legs, pack your bag and set out your clothes. If you don't sleep well tonight, that's common and usually fine."
        case 2...6: "Runs are short and easy now. \(isLong ? "Eat plenty of carbs and drink as usual. " : "")Rest won't cost you any fitness this late."
        case 7...21 where race.distance != .firstFiveK: "Your runs get shorter as the race gets closer. That's on purpose, so your legs arrive fresh."
        default: "Keep following Today. Try your race shoes, clothes and snacks on a normal run first."
        }
    }

    // MARK: Does the training fit?

    /// Only while there is still time to act on it.
    public var readinessTitle: String? {
        guard let race, daysLeft >= 0 else { return nil }
        return switch coach.readiness(for: race) {
        case .ready: "You've run far enough to be ready"
        case .onTrack: "There's time to get ready"
        case .tooSoon: "This race may be too soon"
        }
    }
    public var readinessText: String? {
        guard let race, daysLeft >= 0 else { return nil }
        switch coach.readiness(for: race) {
        case .ready:
            return "Your longest run in the past 45 days was \(GoalProgress.kilometers(coach.longest(days: 45)))."
        case .onTrack(let spare):
            return spare == 0 ? "Your training needs all the weeks that are left. If you miss some, a later race is always an option."
                              : "Your training leaves about \(spare) \(spare == 1 ? "week" : "weeks") to spare."
        case .tooSoon(let weeks):
            if isToday { return "It's much farther than your recent runs, so it carries more risk. Consider a shorter distance or skipping it. If you go, plan to walk a lot and stop if anything hurts." }
            return "Building up safely takes about \(weeks) \(weeks == 1 ? "week" : "weeks"). Ask the organizer about a shorter distance or a later date. The app won't rush your training to fit."
        }
    }
    public var isTooSoon: Bool {
        if let race, case .tooSoon = coach.readiness(for: race) { return true }
        return false
    }

    /// Offered when following the current goal would never lead to this distance.
    public var suggestedGoal: Goal? {
        guard let race, daysLeft > 0, let goal = state.profile.goal, goal != race.distance, coach.readiness(for: race) != .ready else { return nil }
        if RaceCoach.path(to: goal).contains(where: { $0.goal == race.distance }) { return nil }
        // Every plan starts by building up to a 5K.
        return race.distance == .firstFiveK ? nil : race.distance
    }

    public var doctorNote: String? {
        race?.distance == .marathon ? "Talk to your doctor before a marathon, especially if you have a health condition. It's far longer than any training run." : nil
    }

    // MARK: Packing

    private var expectedMinutes: Int { Int((race?.kilometers ?? 0) * coach.pace) }
    public var packing: [PackingItem] { race.map { PackingItem.list(for: $0, minutes: expectedMinutes) } ?? [] }
    public func isPacked(_ item: PackingItem) -> Bool { race?.packed.contains(item.id) == true }
    public var packedCount: Int { packing.filter(isPacked).count }
    public var packingLine: String { packedCount == packing.count ? "Everything is packed" : "\(packedCount) of \(packing.count) packed" }

    // MARK: Pacing

    private var plan: PacePlan? { race.map { PacePlan(distance: $0.distance, usualPace: coach.measuredPace, settings: state.engine.settings) } }

    public var paceRows: [PaceRow] {
        plan?.parts.map { part in
            PaceRow(name: part.name, distance: "\(Self.kilometers(part.from)) to \(GoalProgress.kilometers(part.to))", advice: part.advice,
                    pace: part.pace.map { pace in
                        let low = Wording.pace(pace.lowerBound), high = Wording.pace(pace.upperBound)
                        return low == high ? "About \(low) per km" : "\(low) to \(high) per km"
                    })
        } ?? []
    }
    private static func kilometers(_ value: Double) -> String { String(GoalProgress.kilometers(value).dropLast(3)) }

    public var paceNote: String {
        guard let finish = plan?.finish else {
            return "Go by feel for now. Once your Watch has recorded three runs of 2 km or more, you'll see your own pace here."
        }
        return "At your usual pace this takes about \(Wording.duration(finish.lowerBound)) to \(Wording.duration(finish.upperBound)). It's a guide, not a target. Heat, hills and crowds all add time."
    }

}

extension AppModel {
    /// Adds or changes the race. What is already packed stays packed.
    public func saveRace(name: String, distance: Goal, day: Day) {
        guard day >= today, Race.distances.contains(distance) else { return }
        state.setRace(Race(name: name, distance: distance, day: day, packed: state.profile.race?.packed ?? []))
        recalculate()
    }

    public func removeRace() {
        state.setRace(nil)
        recalculate()
    }

    public func togglePacked(_ id: String) {
        guard var race = state.profile.race else { return }
        if race.packed.remove(id) == nil { race.packed.insert(id) }
        state.setRace(race)
        save()
    }

    /// For a race on an earlier day. On race day the usual "How did it go?" sheet asks instead.
    public func reportPastRace(finished: Bool, feeling: RunFeeling) {
        sheet = nil
        rewards += state.reportPastRace(finished: finished, feeling: feeling, today: today)
        recalculate()
    }
}
