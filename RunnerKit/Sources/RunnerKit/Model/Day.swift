import Foundation

/// A calendar day, without a time. Rules such as "two days since the last run"
/// are about days, and comparing raw dates would make them depend on the hour.
public struct Day: Hashable, Comparable, Codable, Sendable {
    public let number: Int

    public init(number: Int) { self.number = number }

    public init(_ date: Date, calendar: Calendar = .current) {
        // Take the local year, month and day, then count in UTC, so a clock change can't shift the count.
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        let midnight = utc.date(from: parts) ?? date
        number = Int((midnight.timeIntervalSinceReferenceDate / 86_400).rounded(.down))
    }

    public static func < (a: Day, b: Day) -> Bool { a.number < b.number }
    public static func - (a: Day, b: Day) -> Int { a.number - b.number }
    public func adding(_ days: Int) -> Day { Day(number: number + days) }
}
