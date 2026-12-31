import Foundation
import Observation

/// The shoe page, its card on Progress and the line in the recap.
@MainActor @Observable
public final class ShoesViewModel {
    private let app: AppModel
    public init(app: AppModel) { self.app = app }

    private var state: RunnerState { app.state }
    private var settings: GuidanceSettings { state.engine.settings }
    private var rack: ShoeRack { state.log.shoes ?? ShoeRack() }

    public struct Pair: Identifiable, Equatable, Sendable {
        public var id: UUID
        public var name: String
        public var isMain: Bool
        public var isRetired: Bool
        public var distance: String
        public var kilometers: Double
        /// How much of the usual range is used, from 0 to 1.
        public var fraction: Double
        public var status: String
        public var detail: String
        public var isDue: Bool
    }

    public var pairs: [Pair] { rack.active.map(describe) }
    public var retired: [Pair] { rack.retired.map(describe) }
    public func pair(_ id: UUID) -> Pair? { rack.pair(id).map(describe) }
    public var hasPairs: Bool { !rack.pairs.isEmpty }
    /// Where on the bar the first look falls.
    public var firstCheckFraction: Double { settings.shoeFirstCheck / settings.shoeUsualEnd }
    public var today: Day { app.today }

    private func describe(_ shoe: Shoe) -> Pair {
        let wear = state.wear(of: shoe), runs = rack.runs(in: shoe.id)
        let hasEstimate = runs.contains(where: \.isEstimate)
        let distance = GoalProgress.kilometers(wear.kilometers)
        let status: String, detail: String
        if let day = shoe.retired {
            (status, detail) = ("Retired \(day.dateText)", "\(Self.count(runs.count)) together.")
        } else {
            switch wear.stage {
            case .settled:
                status = "Nothing to check yet"
                detail = forecast(for: shoe, wear: wear) ?? "First look at about \(Int(settings.shoeFirstCheck)) km."
            case .lookDue: (status, detail) = ("Worth a look", "Many pairs show wear from about here. Yours may be fine.")
            case .looksFine:
                status = "You checked them"
                detail = "Next look at about \(Int((shoe.checkedAt ?? 0) + settings.shoeCheckEvery)) km."
            case .pastRange:
                status = "Past the usual range"
                detail = wear.isDue ? "Most pairs are worn by now, so look them over." : "You checked them. If they still feel good, that counts."
            }
        }
        return Pair(id: shoe.id, name: shoe.name, isMain: shoe.id == rack.main, isRetired: shoe.retired != nil,
                    distance: hasEstimate ? "About \(distance)" : distance, kilometers: wear.kilometers,
                    fraction: min(wear.kilometers / settings.shoeUsualEnd, 1), status: status, detail: detail,
                    isDue: shoe.retired == nil && wear.isDue)
    }

    /// Only with three runs in the past four weeks. Fewer say too little about the coming ones.
    private func forecast(for shoe: Shoe, wear: ShoeWear) -> String? {
        let recent = rack.runs(in: shoe.id).filter { app.today - $0.day < 28 }
        guard recent.count >= 3 else { return nil }
        let days = max(14, min(28, app.today - shoe.started + 1))
        let perWeek = recent.reduce(0) { $0 + $1.kilometers } / Double(days) * 7
        let weeks = Int(((settings.shoeFirstCheck - wear.kilometers) / perWeek).rounded(.up))
        guard weeks <= 52 else { return "First look at about \(Int(settings.shoeFirstCheck)) km, more than a year away at this rate." }
        return "First look in about \(weeks) \(weeks == 1 ? "week" : "weeks") at this rate."
    }

    // MARK: Reminders

    /// One line on Today, only when a pair is due a look. Health concerns always come first.
    public var reminder: (id: UUID, text: String)? {
        guard let kind = app.guidance?.activity.kind, ![.getHelp, .seeDoctor].contains(kind), let shoe = state.shoeToCheck else { return nil }
        return (shoe.id, "\(shoe.name) reached \(Int(state.wear(of: shoe).kilometers)) km")
    }

    /// Distance can't see a shoe, so the runner looks and feels.
    public static let signs = [
        "The bottom is worn smooth, or more worn on one side",
        "The foam feels hard when you press it, not a little springy",
        "They feel flat or uncomfortable, even on short runs",
        "Your feet, shins or knees ache in a new way after runs",
    ]
    public static let honesty = "Distance is only a guide. Your weight, your stride, the ground and the shoe all change how long a pair lasts, and no study has found a distance where shoes start to cause injuries. How they look and feel matters more."
    public static let painNote = "New shoes don't fix pain. If something keeps hurting, rest it and talk to a doctor or physical therapist."

    public static let sources = Source.shoes

    // MARK: Adding and changing

    /// What a new pair would start with, shown before the runner saves it.
    public func preview(since day: Day) -> String? {
        let runs = rack.unclaimed(state.runsForShoes(), since: day)
        guard !runs.isEmpty else { return nil }
        let total = runs.reduce(0) { $0 + $1.kilometers }
        return "\(Self.count(runs.count)) since then \(runs.count == 1 ? "adds" : "add") \(runs.contains(where: \.isEstimate) ? "about " : "")\(GoalProgress.kilometers(total))."
    }

    public static func cleaned(_ name: String) -> String? {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : String(name.prefix(40))
    }

    public func add(name: String, started: Day, extraKilometers: Double = 0, isMain: Bool = true) {
        guard let name = Self.cleaned(name) else { return }
        let found = state.runsForShoes()
        app.changeShoes { $0.add(Shoe(name: name, started: min(started, app.today), extraKilometers: max(0, extraKilometers)), found: found, isMain: isMain) }
    }
    public func rename(_ id: UUID, to name: String) {
        guard let name = Self.cleaned(name) else { return }
        app.changeShoes { $0.rename(id, to: name) }
    }
    public func setKilometers(_ total: Double, on id: UUID) { app.changeShoes { $0.setKilometers(total, on: id) } }
    public func stillGood(_ id: UUID) { app.changeShoes { $0.markChecked(id) } }
    public func makeMain(_ id: UUID) { app.changeShoes { $0.makeMain(id) } }
    public func retire(_ id: UUID) { app.changeShoes { $0.retire(id, on: app.today) } }
    public func bringBack(_ id: UUID) { app.changeShoes { $0.bringBack(id) } }
    public func delete(_ id: UUID) { app.changeShoes { $0.delete(id) } }

    // MARK: Which pair for which run

    public struct Run: Identifiable, Equatable, Sendable {
        public var id: UUID
        public var day: Day
        public var distance: String
        public var shoe: UUID?
        public var shoeName: String
    }

    public func recentRuns(in id: UUID) -> [Run] { rack.runs(in: id).prefix(10).map(describe) }

    /// The longest run of a day, which is the one its recap is about.
    public func run(on day: Day) -> Run? {
        guard hasPairs else { return nil }
        return rack.runs.filter { $0.day == day }.max { $0.kilometers < $1.kilometers }.map(describe)
    }

    public func move(run: UUID, to shoe: UUID?) { app.changeShoes { $0.move(run: run, to: shoe) } }

    private func describe(_ run: ShoeRun) -> Run {
        let distance = GoalProgress.kilometers(run.kilometers)
        return Run(id: run.id, day: run.day, distance: run.isEstimate ? "About \(distance)" : distance, shoe: run.shoe,
                   shoeName: rack.pair(run.shoe)?.name ?? "Another pair")
    }

    private static func count(_ runs: Int) -> String { "\(runs) \(runs == 1 ? "run" : "runs")" }
}
