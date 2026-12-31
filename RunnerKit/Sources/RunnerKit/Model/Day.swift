import Foundation

/// A calendar day, without a time. Rules such as "two days since the last run"
/// are about days, and comparing raw dates would make them depend on the hour.
public struct Day: Hashable, Comparable, Codable, Sendable {
    public let number: Int

    public init(number: Int) { self.number = number }

    public init(_ date: Date, calendar: Calendar = .current) {
        // Take the local year, month and day, then count in UTC, so a clock change can't shift the count.
        // The time zone is the runner's, but the numbering is always Gregorian. In the Buddhist calendar this is the year 2569.
        var local = Calendar(identifier: .gregorian)
        local.timeZone = calendar.timeZone
        let parts = local.dateComponents([.year, .month, .day], from: date)
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        let midnight = utc.date(from: parts) ?? date
        number = Int((midnight.timeIntervalSinceReferenceDate / 86_400).rounded(.down))
    }

    /// Midnight in UTC, for calendar pages and dates on postcards. Always read it with `Day.utc`.
    public var date: Date { Date(timeIntervalSinceReferenceDate: Double(number) * 86_400) }
    public static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()

    private static let style = Date.FormatStyle(timeZone: TimeZone(secondsFromGMT: 0)!)
    /// "Jan 12, 2027"
    public var dateText: String { date.formatted(Self.style.month(.abbreviated).day().year()) }
    /// "Jan 12"
    public var shortText: String { date.formatted(Self.style.month(.abbreviated).day()) }
    /// "Tuesday, January 12"
    public var longText: String { date.formatted(Self.style.weekday(.wide).month(.wide).day()) }
    /// "Tuesday"
    public var weekday: String { date.formatted(Self.style.weekday(.wide)) }
    /// "January"
    public var monthName: String { date.formatted(Self.style.month(.wide)) }
    /// "January 2027"
    public var monthText: String { date.formatted(Self.style.month(.wide).year()) }

    /// Whether the moon is full on this day, counted in average months from a known new moon. It can be a day off.
    public var hasFullMoon: Bool {
        // The new moon of January 6, 2000, in days before 2001 began.
        let month = 29.530588, newMoon = -360.24
        let age = (Double(number) + 0.5 - newMoon).truncatingRemainder(dividingBy: month)
        return abs((age < 0 ? age + month : age) - month / 2) <= 0.5
    }

    public static func < (a: Day, b: Day) -> Bool { a.number < b.number }
    public static func - (a: Day, b: Day) -> Int { a.number - b.number }
    public func adding(_ days: Int) -> Day { Day(number: number + days) }
}
