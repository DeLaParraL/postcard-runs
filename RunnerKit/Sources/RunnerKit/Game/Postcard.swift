import Foundation

public struct Postcard: Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    /// How the runner earns it, in the words shown under the card.
    public var how: String
    /// The picture's name in the app's asset catalog.
    public var art: String
    public var artDescription: String
}

public enum PostcardCatalog {
    /// Earned once each, for something the runner did for the first time.
    public static let milestones: [Postcard] = [
        Postcard(id: "first-run", name: "First Light", how: "Finish your first run", art: "card-morning", artDescription: "A skyline on a clear morning"),
        Postcard(id: "nonstop-5", name: "First 5 Minutes", how: "Run 5 minutes without stopping", art: "card-beach", artDescription: "A palm tree on a sandy beach"),
        Postcard(id: "nonstop-10", name: "Ten Minutes", how: "Run 10 minutes without stopping", art: "card-city", artDescription: "A skyline at sunset"),
        Postcard(id: "nonstop-20", name: "Twenty Nonstop", how: "Run 20 minutes without stopping", art: "card-pier-dawn", artDescription: "A pier house at dawn"),
        Postcard(id: "nonstop-30", name: "Thirty Nonstop", how: "Run 30 minutes without stopping", art: "card-morning-violet", artDescription: "A skyline under a violet sky"),
        Postcard(id: "first-5k", name: "First 5K", how: "Run 5 km without stopping", art: "card-beach-night", artDescription: "A palm tree on a beach at night"),
        Postcard(id: "first-10k", name: "Ten K Tower", how: "Cover 10 km in one run", art: "card-city-gold", artDescription: "A skyline in golden light"),
        Postcard(id: "first-half", name: "Halfway Harbor", how: "Cover a half marathon in one run", art: "card-pier-violet", artDescription: "A pier house under a violet sky"),
        Postcard(id: "first-marathon", name: "The Long Shore", how: "Cover a marathon in one run", art: "card-beach-dawn", artDescription: "A palm tree on a beach at dawn"),
    ]

    /// Earned with every five stamps, in this order, and then again from the start.
    public static let stampCards: [Postcard] = [
        Postcard(id: "sunset-pier", name: "Sunset Pier", how: "Earn five stamps", art: "card-pier", artDescription: "A pier house over the sea at sunset"),
        Postcard(id: "palm-boulevard", name: "Palm Boulevard", how: "Earn five stamps", art: "card-city-teal", artDescription: "A skyline in teal evening light"),
        Postcard(id: "neon-harbor", name: "Neon Harbor", how: "Earn five stamps", art: "card-pier-night", artDescription: "A pier house at night"),
        Postcard(id: "golden-shore", name: "Golden Shore", how: "Earn five stamps", art: "card-beach-gold", artDescription: "A palm tree on a golden beach"),
    ]

    /// The card for a completed set of five stamps, counting from zero.
    public static func stampCard(set: Int) -> Postcard {
        var card = stampCards[set % stampCards.count]
        let edition = set / stampCards.count + 1
        if edition > 1 {
            card.id += "-\(edition)"
            card.name += " No. \(edition)"
        }
        return card
    }

    public static func postcard(id: String) -> Postcard? {
        if let card = milestones.first(where: { $0.id == id }) { return card }
        for (index, card) in stampCards.enumerated() where id == card.id || id.hasPrefix(card.id + "-") {
            let edition = Int(id.dropFirst(card.id.count + 1)) ?? 1
            return stampCard(set: (edition - 1) * stampCards.count + index)
        }
        return nil
    }

    static func isEarned(_ card: Postcard, minutes: Double, ranFiveK: Bool, kilometers: Double) -> Bool {
        switch card.id {
        case "first-run": true
        case "nonstop-5": minutes >= 5
        case "nonstop-10": minutes >= 10
        case "nonstop-20": minutes >= 20
        case "nonstop-30": minutes >= 30
        case "first-5k": ranFiveK
        // Longer distances may include walking, and a Watch can read slightly short.
        case "first-10k": kilometers >= 9.95
        case "first-half": kilometers >= 21
        case "first-marathon": kilometers >= 42
        default: false
        }
    }

    static func earnedMilestones(by result: RunResult, stretch: RunStretch?, kilometers: Double?) -> [Postcard] {
        milestones.filter { card in
            isEarned(card, minutes: max(result.nonstopMinutes, stretch?.minutes ?? 0),
                     ranFiveK: result.isNonstopFiveK || (stretch?.kilometers ?? 0) >= 5,
                     kilometers: kilometers ?? (result.run.race?.isRace == true && result.finishedEveryPart ? result.run.race?.kilometers ?? 0 : 0))
        }
    }
}

public enum Reward: Equatable, Sendable {
    case stamp(filled: Int, source: Stamp.Source)
    /// A lesson turned today's rest stamp gold.
    case goldEdge(filled: Int)
    case postcard(Postcard)
    case newStage(Stage)
}

extension RunnerProfile {
    public static let stampsPerPostcard = 5

    /// Stamps on the postcard being filled now, 0 to 4.
    public var stampsOnCard: Int { stamps.count % Self.stampsPerPostcard }
    public var cardInProgress: Postcard { PostcardCatalog.stampCard(set: stamps.count / Self.stampsPerPostcard) }
    public func hasStamp(on day: Day) -> Bool { stamps.contains { $0.day == day } }

    public func stamp(on day: Day) -> Stamp? { stamps.first { $0.day == day } }

    /// Which places on the postcard shown today are gold, counted from 1.
    public func goldPlaces(filled: Int) -> Set<Int> {
        Set(stamps.suffix(filled).enumerated().filter { $1.isGold }.map { $0.offset + 1 })
    }

    /// Adds at most one stamp a day, and the postcard when the fifth lands.
    mutating func addStamp(_ source: Stamp.Source, on day: Day) -> [Reward] {
        guard !hasStamp(on: day) else { return [] }
        let card = cardInProgress
        stamps.append(Stamp(day: day, source: source))
        let isFull = stampsOnCard == 0
        var rewards: [Reward] = [.stamp(filled: isFull ? Self.stampsPerPostcard : stampsOnCard, source: source)]
        if isFull { rewards += addPostcard(card, on: day) }
        return rewards
    }

    mutating func addPostcard(_ card: Postcard, on day: Day) -> [Reward] {
        guard !postcards.contains(where: { $0.id == card.id }) else { return [] }
        postcards.append(EarnedPostcard(id: card.id, day: day))
        return [.postcard(card)]
    }
}
