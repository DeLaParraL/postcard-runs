import Foundation

public struct Postcard: Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    /// How the runner earns it, in the words shown under the card.
    public var how: String
    /// The picture's name in the app's asset catalog.
    public var art: String
    public var artDescription: String
    /// Shown as "???" until it is earned, so finding it is a surprise.
    public var isSecret = false
    /// Printed on the picture of a race postcard, such as "June 14".
    public var banner: String?
    public var isRace: Bool { id.hasPrefix("race-") }

    /// The card as this runner earned it, with their race's name and date.
    func earned(on day: Day, title: String?) -> Postcard {
        guard let title else { return self }
        var card = self
        (card.name, card.banner) = (title, "\(name), \(day.dateText)")
        return card
    }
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

    /// Earned for sticking with it. Runs count only on days the app suggested one, and rest counts toward the rest.
    public static let steadyFirsts: [Postcard] = [
        Postcard(id: "hard-1", name: "Thunder Road", how: "Finish your first hard session", art: "card-storm", artDescription: "Lightning over a dark road"),
        Postcard(id: "runs-10", name: "Track Ten", how: "Finish 10 suggested runs", art: "card-track", artDescription: "A running track in front of a cheering crowd"),
        Postcard(id: "month-in", name: "One Month In", how: "Earn 12 stamps over a month or more", art: "card-campfire", artDescription: "A tent and campfire under a full moon"),
        Postcard(id: "runs-25", name: "The Big Dipper", how: "Finish 25 suggested runs", art: "card-coaster", artDescription: "A roller coaster at sunset"),
        Postcard(id: "goal-kept", name: "True North", how: "Stick with one goal for 8 weeks", art: "card-truenorth", artDescription: "A sailing ship under a bright star"),
        Postcard(id: "runs-50", name: "Fifty Up", how: "Finish 50 suggested runs", art: "card-fifty", artDescription: "A runner on a city road between flags that say 50"),
        Postcard(id: "stamps-50", name: "Air Mail", how: "Earn 50 stamps", art: "card-mailplane", artDescription: "A red plane dropping letters over green hills"),
        Postcard(id: "stamps-100", name: "The Hundred", how: "Earn 100 stamps", art: "card-hundred", artDescription: "A gold trophy above a city at sunset"),
        Postcard(id: "runs-100", name: "Stadium Lights", how: "Finish 100 suggested runs", art: "card-stadium", artDescription: "A full stadium with a sign that says 100 runs"),
    ]

    /// Surprises. The app never hints at how to earn one, and shows the reason only afterward.
    public static let secrets: [Postcard] = [
        ("one-year", "One Whole Year", "Kept going for a whole year", "year", "Fireworks over a city, with the words one year"),
        ("new-year", "Stroke of Midnight", "Earned a stamp on New Year's Day", "midnight", "A clock tower at midnight with confetti"),
        ("halloween", "Pumpkin Hollow", "Earned a stamp on Halloween", "pumpkins", "Glowing pumpkins and a ghost by a dark house"),
        ("leap-day", "Leap Frog Pond", "Earned a stamp on February 29", "frogpond", "Frogs on lily pads among fireflies"),
        ("midsummer", "Midnight Sun", "Earned a stamp around the summer solstice", "midsun", "A sun that never sets between two mountains"),
        ("four-seasons", "Four Seasons", "Earned stamps in all four seasons", "fourtrees", "One tree in winter, spring, summer and fall"),
        ("every-weekday", "Seven Doors", "Earned a stamp on every day of the week", "rowhouses", "Seven colorful houses, one for each day"),
        ("five-holidays", "Festival of Lights", "Earned stamps on 5 holidays", "lanterns", "Glowing lanterns rising over water"),
        ("ten-gold", "Sunken Treasure", "Earned 10 gold stamps", "treasure", "A treasure chest on the sea floor"),
        ("all-lessons", "The Secret Library", "Finished every lesson", "library", "A tall window between shelves of books"),
        ("full-house", "Full House", "Filled one postcard with five kinds of stamp", "arcade", "Five arcade machines: run, walk, lift, learn and rest"),
        ("full-moon", "Moonlight Whale", "Earned a stamp on the day of a full moon", "whalemoon", "A whale leaping in front of a full moon"),
        ("new-goal", "A New Way", "Changed your goal along the way", "signpost", "A signpost where two paths split"),
        ("cards-25", "Out of This World", "Collected 25 postcards", "space", "A rocket flying past a ringed planet"),
    ].map { Postcard(id: $0.0, name: $0.1, how: $0.2, art: "card-" + $0.3, artDescription: $0.4, isSecret: true) }

    /// Earned by finishing a race on its day, whatever the time and with any number of walk breaks.
    /// The runner's own race name and date go on top of the picture.
    public static let raceFinishes: [Postcard] = [
        Postcard(id: "race-5k", name: "5K Finish Line", how: "Finish a 5K race", art: "card-race-5k", artDescription: "A finish arch under a wide sky"),
        Postcard(id: "race-10k", name: "10K Finish Line", how: "Finish a 10K race", art: "card-race-10k", artDescription: "A finish arch under a wide sky"),
        Postcard(id: "race-half", name: "Half Marathon Finish Line", how: "Finish a half marathon race", art: "card-race-half", artDescription: "A finish arch under a wide sky"),
        Postcard(id: "race-marathon", name: "Marathon Finish Line", how: "Finish a marathon race", art: "card-race-marathon", artDescription: "A finish arch under a wide sky"),
    ]

    public static func raceFinish(_ distance: Goal) -> Postcard? {
        Race.distances.firstIndex(of: distance).map { raceFinishes[$0] }
    }

    public static let milestones = runningFirsts + careFirsts + steadyFirsts + raceFinishes + secrets
    /// How many different postcards there are.
    public static var count: Int { milestones.count + stampCards.count }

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
        Postcard(id: "snow-village", name: "Snow Village", how: "Earn five stamps", art: "card-snowvillage", artDescription: "A snowy mountain village at night"),
        Postcard(id: "blossom-path", name: "Blossom Path", how: "Earn five stamps", art: "card-blossom", artDescription: "Cherry trees over a path to a mountain"),
        Postcard(id: "sunflower-farm", name: "Sunflower Farm", how: "Earn five stamps", art: "card-sunflowers", artDescription: "A field of sunflowers by a red barn"),
        Postcard(id: "maple-valley", name: "Maple Valley", how: "Earn five stamps", art: "card-maple", artDescription: "A bridge through red and gold trees"),
        Postcard(id: "night-train", name: "Night Train", how: "Earn five stamps", art: "card-train", artDescription: "A pink train crossing a tall bridge"),
        Postcard(id: "drive-in", name: "Starlight Drive-In", how: "Earn five stamps", art: "card-drivein", artDescription: "Cars at a drive-in movie"),
        Postcard(id: "lavender-hills", name: "Lavender Hills", how: "Earn five stamps", art: "card-lavender", artDescription: "Rows of lavender below a farmhouse"),
        Postcard(id: "iceberg-bay", name: "Iceberg Bay", how: "Earn five stamps", art: "card-iceberg", artDescription: "Penguins and a whale near an iceberg"),
        Postcard(id: "rooftop-garden", name: "Rooftop Garden", how: "Earn five stamps", art: "card-rooftop", artDescription: "Plants and string lights above the city"),
        Postcard(id: "koi-garden", name: "Koi Garden", how: "Earn five stamps", art: "card-koi", artDescription: "Koi swimming below a red bridge"),
        Postcard(id: "desert-stars", name: "Desert Stars", how: "Earn five stamps", art: "card-dunes", artDescription: "Camels crossing dunes at night"),
        Postcard(id: "volcano-island", name: "Volcano Island", how: "Earn five stamps", art: "card-volcano", artDescription: "A glowing volcano between palm trees"),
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

    /// The newest stamps, for a postcard showing this many.
    public func newestStamps(_ filled: Int) -> [Stamp] { Array(stamps.suffix(filled)) }

    /// Adds at most one stamp a day, and the postcard when the fifth lands.
    mutating func addStamp(_ source: Stamp.Source, on day: Day) -> [Reward] {
        guard !hasStamp(on: day) else { return [] }
        let card = cardInProgress
        stamps.append(Stamp(day: day, source: source))
        // A run can be reported a few days late.
        stamps.sort { $0.day < $1.day }
        let isFull = stampsOnCard == 0
        var rewards: [Reward] = [.stamp(filled: isFull ? Self.stampsPerPostcard : stampsOnCard, source: source)]
        if isFull { rewards += addPostcard(card, on: day) }
        return rewards
    }

    mutating func addPostcard(_ card: Postcard, on day: Day, title: String? = nil) -> [Reward] {
        guard !postcards.contains(where: { $0.id == card.id }) else { return [] }
        postcards.append(EarnedPostcard(id: card.id, day: day, title: title))
        return [.postcard(card.earned(on: day, title: title))]
    }
}
