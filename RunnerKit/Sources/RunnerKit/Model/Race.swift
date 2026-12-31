import Foundation

/// A race the runner signed up for. It syncs with their goals, so it must never hold a finish time or a health reading.
public struct Race: Codable, Equatable, Sendable {
    public static let distances: [Goal] = [.firstFiveK, .tenK, .halfMarathon, .marathon]
    public static let longestName = 40

    public var name: String
    public var distance: Goal
    public var day: Day
    /// The ids of the packing list items already in the bag.
    public var packed: Set<String>

    public init(name: String, distance: Goal, day: Day, packed: Set<String> = []) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.name = trimmed.isEmpty ? "My \(distance.shortName)" : String(trimmed.prefix(Self.longestName))
        self.distance = distance
        self.day = day
        self.packed = packed
    }

    public var kilometers: Double { distance.kilometers ?? 5 }
    public func daysLeft(from today: Day) -> Int { day - today }
}

/// Something to bring, with why when that isn't obvious.
public struct PackingItem: Identifiable, Equatable, Sendable {
    public enum Place: String, CaseIterable, Sendable {
        case wear = "Wear", bring = "Bring", after = "For afterward"
    }
    public var id: String
    public var place: Place
    public var name: String
    public var note: String?

    /// What suits this race. Longer races need food and something against rubbing.
    /// `minutes` is how long the runner may be out there.
    public static func list(for race: Race, minutes: Int) -> [PackingItem] {
        var items = [
            PackingItem(id: "shoes", place: .wear, name: "The shoes you train in", note: "New shoes can give you blisters, so save them for later."),
            PackingItem(id: "clothes", place: .wear, name: "Clothes and socks you've run in", note: "You'll warm up, so dress for a day that's a little warmer."),
            PackingItem(id: "layer", place: .wear, name: "An old layer for the start", note: "Waiting around can get cold."),
            PackingItem(id: "bib", place: .bring, name: "Race number and pins", note: "If there's space on the back, write down an emergency contact."),
            PackingItem(id: "watch", place: .bring, name: "Charged Watch and phone"),
            PackingItem(id: "id", place: .bring, name: "ID, and how you're getting there"),
            PackingItem(id: "medicine", place: .bring, name: "Any medicine you may need", note: "Such as an inhaler."),
            PackingItem(id: "sun", place: .bring, name: "Sunscreen or a rain layer", note: "Check the forecast the night before."),
        ]
        if minutes > 60 {
            items.append(PackingItem(id: "fuel", place: .bring, name: "The drink and snacks you trained with", note: "Race day isn't the day to try something new."))
            items.append(PackingItem(id: "balm", place: .bring, name: "Balm or petroleum jelly", note: "Put it where skin or clothes rub."))
        }
        items.append(PackingItem(id: "dry", place: .after, name: "Dry clothes and warm socks"))
        items.append(PackingItem(id: "snack", place: .after, name: "Water and a snack you like"))
        return items
    }
}
