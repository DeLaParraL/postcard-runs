import Foundation

/// The part of the day, for the greeting and the scene behind Today.
/// It uses clock hours, because real sunrise times would need the runner's location.
public enum TimeOfDay: String, CaseIterable, Sendable {
    case sunrise, day, sunset, night

    public init(hour: Int) {
        switch hour {
        case 5..<12: self = .sunrise
        case 12..<17: self = .day
        case 17..<20: self = .sunset
        default: self = .night
        }
    }

    public init(_ date: Date, calendar: Calendar = .current) { self.init(hour: calendar.component(.hour, from: date)) }

    public var greeting: String {
        switch self {
        case .sunrise: "Good morning"
        case .day: "Good afternoon"
        case .sunset, .night: "Good evening"
        }
    }

    /// The picture's name in the app's asset catalog.
    public var scene: String {
        switch self {
        case .sunrise: "scene-sunrise"
        case .day: "scene-day"
        case .sunset: "scene-run"
        case .night: "scene-rest"
        }
    }
}
