import Foundation

/// The two things that decide how well sweat can cool a runner.
public struct Conditions: Equatable, Sendable {
    public var celsius: Double
    /// From 0 to 1.
    public var humidity: Double

    public init(celsius: Double, humidity: Double) {
        self.celsius = celsius
        self.humidity = humidity
    }

    /// Reads what a Watch saved with a run. Some apps save 52 percent as 0.52 and others as 52.
    /// Nil when the humidity makes no sense, because a guess could hide a hot day.
    public init?(celsius: Double, savedHumidity: Double) {
        let share = savedHumidity > 1 ? savedHumidity / 100 : savedHumidity
        guard (0...1).contains(share), (-60...60).contains(celsius) else { return nil }
        self.init(celsius: celsius, humidity: share)
    }

    /// How hot it feels in the shade, in Fahrenheit: the heat index of the US National Weather Service.
    public var feelsLike: Double {
        let t = celsius * 9 / 5 + 32, h = humidity * 100
        let simple = (t + 0.5 * (t + 61 + (t - 68) * 1.2 + h * 0.094)) / 2
        // Below 80 the short formula is the official one. In the cold, heat index means nothing.
        guard simple >= 80 else { return t < 60 ? t : simple }
        var index = -42.379 + 2.04901523 * t + 10.14333127 * h - 0.22475541 * t * h - 0.00683783 * t * t
            - 0.05481717 * h * h + 0.00122874 * t * t * h + 0.00085282 * t * h * h - 0.00000199 * t * t * h * h
        if h < 13, (80...112).contains(t) { index -= (13 - h) / 4 * ((17 - abs(t - 95)) / 17).squareRoot() }
        if h > 85, (80...87).contains(t) { index += (h - 85) / 10 * (87 - t) / 5 }
        return index
    }
}

/// One day's weather, hour by hour. It is kept in memory only and never saved.
public struct DayForecast: Equatable, Sendable {
    public struct Hour: Equatable, Sendable {
        public var start: Date
        public var conditions: Conditions
        public var isStormy: Bool
        public init(start: Date, conditions: Conditions, isStormy: Bool = false) {
            self.start = start
            self.conditions = conditions
            self.isStormy = isStormy
        }
        func contains(_ date: Date) -> Bool { date >= start && date < start.addingTimeInterval(3600) }
    }

    public var hours: [Hour]
    public var fetched: Date
    public var credit: WeatherCredit

    public init(hours: [Hour], fetched: Date, credit: WeatherCredit) {
        self.hours = hours.sorted { $0.start < $1.start }
        self.fetched = fetched
        self.credit = credit
    }

    public func hour(at date: Date) -> Hour? { hours.first { $0.contains(date) } }
}

/// Apple requires its name or mark, and a link to its sources, wherever its weather is shown.
public struct WeatherCredit: Equatable, Sendable {
    public var name: String
    public var mark: URL?
    public var legalPage: URL
    public init(name: String, mark: URL?, legalPage: URL) {
        self.name = name
        self.mark = mark
        self.legalPage = legalPage
    }
}
