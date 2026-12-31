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
    public static let runningFirsts: [Postcard] = [
        Postcard(id: "first-run", name: "First Light", how: "Finish your first run", art: "card-morning", artDescription: "A skyline on a clear morning"),
        Postcard(id: "nonstop-5", name: "First 5 Minutes", how: "Run 5 minutes without stopping", art: "card-beach", artDescription: "A palm tree on a sandy beach"),
        Postcard(id: "nonstop-10", name: "Ten Minutes", how: "Run 10 minutes without stopping", art: "card-city", artDescription: "A skyline at sunset"),
        Postcard(id: "nonstop-20", name: "Windmill Hill", how: "Run 20 minutes without stopping", art: "card-windmills", artDescription: "Windmills over rows of tulips"),
        Postcard(id: "nonstop-30", name: "Up and Away", how: "Run 30 minutes without stopping", art: "card-balloons", artDescription: "Hot air balloons over green hills"),
        Postcard(id: "first-5k", name: "First 5K", how: "Run 5 km without stopping", art: "card-finish", artDescription: "A finish line with confetti and a sign that says you did it"),
        Postcard(id: "first-10k", name: "Canyon Ten", how: "Cover 10 km in one run", art: "card-canyon", artDescription: "A desert road between red cliffs"),
        Postcard(id: "first-half", name: "Halfway Bridge", how: "Cover a half marathon in one run", art: "card-bridge", artDescription: "A sailboat under a red suspension bridge"),
        Postcard(id: "first-marathon", name: "Northern Lights", how: "Cover a marathon in one run", art: "card-aurora", artDescription: "Green northern lights over a mountain cabin"),
    ]

    /// Earned for looking after yourself. None of them rewards a streak or an extra run.
    public static let careFirsts: [Postcard] = [
        Postcard(id: "care-rest", name: "Hammock Cove", how: "Rest on 5 days when you need it", art: "card-hammock", artDescription: "A hammock between two palm trees"),
        Postcard(id: "care-lessons", name: "Guiding Light", how: "Finish 5 different lessons", art: "card-lighthouse", artDescription: "A lighthouse shining over the sea at night"),
        Postcard(id: "care-food", name: "Neon Diner", how: "Finish both food lessons", art: "card-diner", artDescription: "A neon diner with a sign that says refuel"),
        Postcard(id: "care-comeback", name: "Flamingo Lagoon", how: "Run again after 10 days or more away", art: "card-flamingos", artDescription: "Flamingos in a lagoon at sunset"),
        Postcard(id: "care-every-kind", name: "All the Fun", how: "Earn a stamp for a run, a walk, strength, a lesson and rest", art: "card-funfair", artDescription: "A lit ferris wheel on a pier"),
    ]

    public static let milestones = runningFirsts + careFirsts

    /// Earned with every five stamps, in this order, and then again from the start.
    public static let stampCards: [Postcard] = [
        Postcard(id: "sunset-pier", name: "Sunset Pier", how: "Earn five stamps", art: "card-pier", artDescription: "A pier house over the sea at sunset"),
        Postcard(id: "palm-boulevard", name: "Palm Boulevard", how: "Earn five stamps", art: "card-boulevard", artDescription: "A pink car on a road lined with palm trees"),
        Postcard(id: "neon-harbor", name: "Neon Harbor", how: "Earn five stamps", art: "card-marina", artDescription: "Three sailboats in a city harbor at night"),
        Postcard(id: "big-wave", name: "The Big Wave", how: "Earn five stamps", art: "card-wave", artDescription: "A surfer riding a tall wave"),
        Postcard(id: "rainbow-falls", name: "Rainbow Falls", how: "Earn five stamps", art: "card-waterfall", artDescription: "A jungle waterfall with a rainbow"),
        Postcard(id: "star-hill", name: "Star Hill", how: "Earn five stamps", art: "card-observatory", artDescription: "An observatory under the Milky Way"),
        Postcard(id: "turtle-reef", name: "Turtle Reef", how: "Earn five stamps", art: "card-reef", artDescription: "A sea turtle over a coral reef"),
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
    /// A run after this many days away earns the welcome-back postcard.
    static let comebackDays = 10

    /// Stamps on the postcard being filled now, 0 to 4.
    public var stampsOnCard: Int { stamps.count % Self.stampsPerPostcard }
    public var cardInProgress: Postcard { PostcardCatalog.stampCard(set: stamps.count / Self.stampsPerPostcard) }
    public func hasStamp(on day: Day) -> Bool { stamps.contains { $0.day == day } }

    public func stamp(on day: Day) -> Stamp? { stamps.first { $0.day == day } }

    /// The picture of every stamp, oldest first. The picture shows how the stamp was earned,
    /// and stamps earned the same way take turns, so two runs in a row look different.
    public var stampArt: [String] {
        var seen: [Stamp.Source: Int] = [:]
        return stamps.map { stamp in
            let number = seen[stamp.source, default: 0] % stamp.source.pictures + 1
            seen[stamp.source, default: 0] += 1
            return "stamp-\(stamp.isGold ? "gold-" : "")\(stamp.source.rawValue)-\(number)"
        }
    }
    /// The pictures of the newest stamps, for a postcard showing this many.
    public func stampArt(filled: Int) -> [String] { Array(stampArt.suffix(filled)) }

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
