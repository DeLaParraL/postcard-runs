import Foundation

/// One runner's five heart rate zones, worked out from their age and resting heart rate.
///
/// This is an estimate: the formula for the highest heart rate is typically off by about 10 beats.
/// So it only ever guides a run, never blocks one, and it is never saved or synced.
/// Once the app can require iOS 27, Apple's own zones (`preferredWorkoutZoneConfiguration`) should replace it.
public struct HeartZones: Equatable, Sendable {
    public struct Zone: Identifiable, Equatable, Sendable {
        public var id: Int { number }
        public var number: Int
        public var name: String
        public var feel: String
        public var effort: String
    }

    public static let all = [
        Zone(number: 1, name: "Very easy", feel: "You can hold a full conversation", effort: "3 to 4"),
        Zone(number: 2, name: "Easy", feel: "You can talk in sentences, but not sing", effort: "5"),
        Zone(number: 3, name: "Steady", feel: "You can manage short sentences", effort: "6"),
        Zone(number: 4, name: "Hard", feel: "You can say a few words at a time", effort: "7 to 8"),
        Zone(number: 5, name: "All out", feel: "You can't talk", effort: "9 to 10"),
    ]

    /// Where zones 2 to 5 begin, as a share of the beats between resting and highest. A guess:
    /// Apple doesn't publish its own, so the Watch may show slightly different ranges.
    static let shares = [0.6, 0.7, 0.8, 0.9]
    static let daysNeeded = 7        // guess
    static let daysUsed = 28         // guess

    public let resting: Double
    public let highest: Double
    /// The first beat of zones 2, 3, 4 and 5.
    public let edges: [Int]

    public init?(age: Int, resting: Double) {
        let highest = 208 - 0.7 * Double(age)
        // Outside these, a typing mistake or a bad reading is likelier than a real runner.
        guard (18...100).contains(age), (30...110).contains(resting), highest - resting >= 40 else { return nil }
        self.resting = resting
        self.highest = highest
        edges = Self.shares.map { Int((resting + $0 * (highest - resting)).rounded()) }
    }

    /// The middle of recent readings, so one odd morning can't move the zones. Nil with too few of them.
    static func usualResting(_ readings: [Day: Double], today: Day) -> Double? {
        let recent = readings.filter { $0.key <= today && today - $0.key < daysUsed }.values.sorted()
        guard recent.count >= daysNeeded else { return nil }
        let middle = recent.count / 2
        return recent.count.isMultiple(of: 2) ? (recent[middle - 1] + recent[middle]) / 2 : recent[middle]
    }

    public func zone(of rate: Double) -> Int { Self.zone(of: rate, edges: edges) }
    /// The Watch is only told the edges, so it can't use a whole `HeartZones`.
    static func zone(of rate: Double, edges: [Int]) -> Int { 1 + edges.count { Int(rate.rounded()) >= $0 } }

    /// The beats covered by one zone or several next to each other, such as "145 to 156 bpm".
    public func range(_ zones: ClosedRange<Int>) -> String {
        let low = zones.lowerBound > 1 ? edges[zones.lowerBound - 2] : nil
        let end = zones.upperBound < 5 ? edges[zones.upperBound - 1] : nil
        return switch (low, end) {
        case let (low?, end?): "\(low) to \(end - 1) bpm"
        case let (nil, end?): "under \(end) bpm"
        case let (low?, nil): "\(low) bpm and up"
        default: "any heart rate"
        }
    }
}

/// How one planned run should feel. The feeling comes first, and the zone only backs it up.
public struct RunFeel: Equatable, Sendable {
    public var title: String
    public var talk: String
    public var effort: String
    /// Nil when heart rate can't guide this run.
    public var zones: ClosedRange<Int>?
    /// What to expect from heart rate during it.
    public var note: String
    /// The highest zone that still counts as easy going. Nil for runs that are meant to be hard.
    public var easyLimit: Int?
    /// The zone to stay at or under. Nil when heart rate can't guide this run.
    public var limit: Int? { easyLimit ?? zones?.upperBound }

    public init(_ run: PlannedRun) {
        let strong = run.segments.filter { $0.kind == .quick }.map(\.minutes).max() ?? 0
        if let race = run.race, race.isRace {
            (title, effort) = race.plan == .marathon ? ("Comfortable at first", "5 to 6") : ("Steady, then strong", race.plan == .tenK ? "6 to 8" : "6 to 7")
            talk = race.plan == .marathon ? "You should be able to talk in sentences for the first half." : "Start at a pace where you can say short sentences. Save the hard work for the end."
            zones = race.plan == .marathon ? 2...3 : race.plan == .tenK ? 3...4 : 3...3
            note = "Race day nerves push heart rate up, so trust how you feel over the number."
        } else if case .new(let variety) = run.change {
            switch variety {
            case .pickups:
                title = "Easy, with a little zip"
                talk = "You can talk in sentences for most of it. The bursts are quick and smooth, and you should finish wanting one more."
                effort = "3 to 5, and 6 to 7 in the bursts"
                zones = 1...2
                easyLimit = 3
                note = "The bursts end before your heart rate catches up, so don't chase a number in them."
            case .play:
                title = "Playful, not a race"
                talk = "Between landmarks, jog until you can talk in sentences again. Then choose the next one."
                effort = "3 to 5, and 6 to 7 to each landmark"
                note = "Your heart rate goes up and down on this one, so there's no zone to watch. Go by feel."
            case .hills:
                title = "Strong up, relaxed down"
                talk = "On the climbs you can say a few words. By the bottom, you can talk again. If you can't, wait a little longer."
                effort = "6 to 7 on the climbs"
                note = "Climbing is hard work even when you move slowly, so there's no zone to watch. Go by feel."
            }
        } else if run.style == .faster {
            title = "Strong, not all out"
            talk = "In the strong parts you can say a few words, but not a sentence. You should feel able to do one more."
            effort = "7 to 8 in the strong parts"
            if strong >= 3 {
                zones = 4...4
                note = "Expect zone 4 by the last minute of a strong part. Heart rate takes time to climb, so don't speed up to chase it."
            } else {
                note = "The strong parts end before your heart rate catches up, so there's no zone to watch. Go by feel."
            }
        } else {
            title = "Easy enough to talk"
            talk = run.hasWalkBreaks ? "You can talk in sentences while you run. If you can't, slow down or walk early."
                                     : "You can talk in sentences the whole way. If you can't, slow down or walk for a bit."
            effort = "3 to 5"
            zones = 1...2
            easyLimit = run.style == .longer ? 3 : 2
            note = run.style == .longer ? "Drifting into zone 3 near the end is normal, because heart rate climbs on longer runs."
                                        : "Zone 1 counts just as much as zone 2. If you drift into zone 3 but can still chat, you're doing it right."
        }
    }
}
