import Foundation

/// One pair of running shoes. A run is stored beside the pair, not inside it,
/// so moving a run to another pair is a change in one place.
public struct Shoe: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    /// The first day the runner ran in them.
    public var started: Day
    /// Distance that no counted run explains, such as walks. It can be negative after a correction.
    public var extraKilometers: Double
    /// The total when the runner last looked them over and said they were fine.
    public var checkedAt: Double?
    /// Set when the runner stops running in them.
    public var retired: Day?

    public init(id: UUID = UUID(), name: String, started: Day, extraKilometers: Double = 0) {
        self.id = id
        self.name = name
        self.started = started
        self.extraKilometers = extraKilometers
    }
}

/// A run's distance, and the pair it was run in.
public struct ShoeRun: Codable, Hashable, Identifiable, Sendable {
    /// The workout's own id in Health, or a new one when the runner reported the run by hand.
    public var id: UUID
    public var day: Day
    public var kilometers: Double
    /// True when there was no distance, so it was worked out from the time.
    public var isEstimate: Bool
    /// False for a run reported by hand, which steps aside if Health turns up with that day's run.
    public var isFromHealth: Bool
    /// Nil when it was run in a pair the app doesn't know.
    public var shoe: UUID?
}

/// Every pair and the runs in them. It is kept on the iPhone, because Health is read
/// only one year back and a pair can last longer than that.
public struct ShoeRack: Codable, Equatable, Sendable {
    public private(set) var pairs: [Shoe] = []
    public private(set) var runs: [ShoeRun] = []
    /// The pair new runs are added to.
    public private(set) var main: UUID?

    public init() {}

    public var active: [Shoe] { pairs.filter { $0.retired == nil }.sorted { ($0.id == main ? 0 : 1, $1.started) < ($1.id == main ? 0 : 1, $0.started) } }
    public var retired: [Shoe] { pairs.filter { $0.retired != nil }.sorted { $0.retired! > $1.retired! } }
    public func pair(_ id: UUID?) -> Shoe? { pairs.first { $0.id == id } }

    /// Newest first.
    public func runs(in id: UUID) -> [ShoeRun] { runs.filter { $0.shoe == id }.sorted { $0.day > $1.day } }

    public func kilometers(on id: UUID) -> Double {
        max(0, runs.filter { $0.shoe == id }.reduce(pair(id)?.extraKilometers ?? 0) { $0 + $1.kilometers })
    }

    // MARK: Counting runs

    /// Adds runs the rack hasn't seen to the main pair. Runs already counted stay where they are,
    /// so choosing a new main pair never rewrites the past.
    mutating func count(_ found: [ShoeRun]) {
        for run in found where run.isFromHealth {
            if let index = runs.firstIndex(where: { $0.id == run.id }) {
                (runs[index].kilometers, runs[index].isEstimate) = (run.kilometers, run.isEstimate)
            } else if let index = runs.firstIndex(where: { $0.day == run.day && !$0.isFromHealth }) {
                // The Watch's record of a run the runner already told us about. Keep the pair they chose.
                let shoe = runs[index].shoe
                runs[index] = run
                runs[index].shoe = shoe
            } else if let pair = pair(main), run.day >= pair.started {
                add(run, to: pair.id)
            }
        }
        guard let pair = pair(main) else { return }
        for run in found where !run.isFromHealth && run.day >= pair.started && !runs.contains(where: { $0.day == run.day }) {
            add(run, to: pair.id)
        }
    }

    private mutating func add(_ run: ShoeRun, to shoe: UUID) {
        var run = run
        run.shoe = shoe
        runs.append(run)
    }

    /// The runs a new pair would start with: those since its first day that no other pair has.
    public func unclaimed(_ found: [ShoeRun], since day: Day) -> [ShoeRun] {
        let taken = Set(runs.filter { $0.shoe != nil }.map(\.id))
        let takenDays = Set(runs.filter { $0.shoe != nil }.map(\.day))
        return found.filter { $0.day >= day && !taken.contains($0.id) && ($0.isFromHealth || !takenDays.contains($0.day)) }
    }

    // MARK: The runner's changes

    mutating func add(_ shoe: Shoe, found: [ShoeRun], isMain: Bool) {
        for run in unclaimed(found, since: shoe.started) {
            runs.removeAll { $0.id == run.id || ($0.shoe == nil && !$0.isFromHealth && $0.day == run.day) }
            add(run, to: shoe.id)
        }
        pairs.append(shoe)
        if isMain || main == nil { main = shoe.id }
    }

    mutating func rename(_ id: UUID, to name: String) { change(id) { $0.name = name } }

    /// The runner's own total wins. The difference is kept beside the runs, so later runs still add up.
    mutating func setKilometers(_ total: Double, on id: UUID) {
        let counted = runs.filter { $0.shoe == id }.reduce(0) { $0 + $1.kilometers }
        change(id) {
            $0.extraKilometers = max(0, total) - counted
            // A lower total would otherwise leave the next check far away.
            if let checked = $0.checkedAt, checked > total { $0.checkedAt = nil }
        }
    }

    mutating func markChecked(_ id: UUID) {
        let total = kilometers(on: id)
        change(id) { $0.checkedAt = total }
    }

    mutating func makeMain(_ id: UUID) {
        guard pair(id)?.retired == nil, pair(id) != nil else { return }
        main = id
    }

    mutating func retire(_ id: UUID, on day: Day) {
        change(id) { $0.retired = day }
        if main == id { main = active.first?.id }
    }

    mutating func bringBack(_ id: UUID) {
        change(id) { $0.retired = nil }
        if main == nil { main = id }
    }

    mutating func delete(_ id: UUID) {
        pairs.removeAll { $0.id == id }
        // The runs stay without a pair. Forgetting them would add them to the main pair next time.
        for index in runs.indices where runs[index].shoe == id { runs[index].shoe = nil }
        if main == id { main = active.first?.id }
    }

    mutating func move(run id: UUID, to shoe: UUID?) {
        guard let index = runs.firstIndex(where: { $0.id == id }) else { return }
        runs[index].shoe = shoe
    }

    private mutating func change(_ id: UUID, _ edit: (inout Shoe) -> Void) {
        guard let index = pairs.firstIndex(where: { $0.id == id }) else { return }
        edit(&pairs[index])
    }
}
