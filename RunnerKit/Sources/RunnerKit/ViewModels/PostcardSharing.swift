import Foundation
import Observation

/// A postcard on its way to a friend. Nothing about the runner's health is on it unless they add it.
@MainActor @Observable
public final class PostcardShareModel {
    public enum Picture: Equatable, Sendable { case art(name: String, description: String), run(RouteArt?, day: Day) }
    public static let longestMessage = 80

    public let title: String
    public let picture: Picture
    /// A race's distance and date, printed on the picture.
    public private(set) var banner: String?
    /// The runner's numbers for this run, each off until they turn it on.
    public let numbers: [String]
    public var addsNumbers = false
    public var message = "" {
        didSet { if message.count > Self.longestMessage { message = String(message.prefix(Self.longestMessage)) } }
    }

    public init(card: Postcard) {
        (title, picture, numbers) = (card.name, .art(name: card.art, description: card.artDescription), [])
        banner = card.banner
    }

    public init(run: RouteRun) {
        title = run.title
        picture = .run(run.art, day: run.day)
        numbers = [run.record.kilometers.map { GoalProgress.kilometers($0) }, Wording.minutes(run.record.minutes.rounded())].compactMap { $0 }
    }

    public var trimmedMessage: String { message.trimmingCharacters(in: .whitespacesAndNewlines) }
    public var numbersLine: String? { addsNumbers && !numbers.isEmpty ? numbers.joined(separator: ", ") : nil }
    /// Read aloud, and used as the picture's description.
    public var spoken: String { [title, banner, trimmedMessage.isEmpty ? nil : trimmedMessage, numbersLine].compactMap { $0 }.joined(separator: ". ") }

    /// Strava has no way for another app to add a picture to a run, so the runner adds it in three steps.
    public static let stravaSteps = [
        "Save the postcard to your photos.",
        "Open your run in Strava, tap the three dots, then Edit Activity.",
        "Choose Add Photos/Videos, pick your postcard and save.",
    ]
    public static let stravaSync = "Is your run missing there? In Strava's settings, open Manage Apps and Devices, then Health, and turn on Automatic Uploads. Strava then brings in runs from Apple's Workout app, which is what your plan uses."
}

public struct RouteRun: Identifiable, Equatable, Sendable {
    public var record: WorkoutRecord
    /// Nil for a treadmill run, which gets its own picture.
    public var art: RouteArt?
    public var id: UUID { record.id }
    public var day: Day { record.day }
    public var title: String { "My \(record.isIndoor ? "treadmill run" : "run"), \(day.shortText)" }
}

/// Postcards drawn from the runner's own routes. They are drawn again each time, so no route is ever saved.
@MainActor @Observable
public final class RoutePostcardsViewModel {
    static let shown = 8
    private let app: AppModel
    public private(set) var runs: [RouteRun] = []
    public private(set) var isLoading = false
    public private(set) var hasLoaded = false
    public init(app: AppModel) { self.app = app }

    /// Routes need Apple Health, and their own yes.
    public var canOffer: Bool { app.usesHealth }
    public var isOn: Bool { app.usesHealth && app.state.log.usesRoutes == true }

    /// Changes when Health brings in runs, which can be after the screen opens. Screens load again when it does.
    public var runCount: Int { app.state.history.workouts.filter { $0.kind == .run }.count }

    public func turnOn() async {
        await app.setUsesRoutes(true)
        await load()
    }

    /// Every recent run, or only the ones from one day. Treadmill runs need no route, so they need no extra yes.
    public func load(only day: Day? = nil) async {
        guard app.usesHealth else {
            runs = []
            return
        }
        guard !isLoading else { return }
        isLoading = true
        defer { (isLoading, hasLoaded) = (false, true) }
        var found: [RouteRun] = []
        for record in app.state.history.workouts.filter({ $0.kind == .run && $0.day <= app.today && (day == nil || $0.day == day) }).sorted(by: { $0.day > $1.day }).prefix(Self.shown) {
            let art = record.isIndoor ? nil : await app.routeArt(of: record)
            if record.isIndoor || art != nil { found.append(RouteRun(record: record, art: art)) }
        }
        runs = found.filter { isOn || $0.record.isIndoor }
    }

    public func run(on day: Day) -> RouteRun? { runs.first { $0.day == day } }

    public static let promise = "Your route is only used to draw the picture. The app cuts off the start and end, shows no map or street names, and never saves the route itself. Runs you record with this app on your Watch keep their route in Apple Health, like runs in Apple's Workout app."
    public static let empty = "No routes yet. An outdoor run with your Watch gets a postcard once its route arrives, which can take a few minutes. A treadmill run gets a picture of its own."
}
