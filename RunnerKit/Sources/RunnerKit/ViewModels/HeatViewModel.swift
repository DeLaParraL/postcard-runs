import Foundation
import Observation

/// The words for running in the heat, on Today and on its own page.
@MainActor @Observable
public final class HeatViewModel {
    public struct HourRow: Identifiable, Equatable, Sendable {
        public var id: Date
        public var time: String
        public var feelsLike: String
        public var level: HeatLevel
        /// From 0 to 1, for the length of its bar.
        public var share: Double
    }

    private let app: AppModel
    private let now: () -> Date
    public init(app: AppModel, now: @escaping () -> Date = Date.init) {
        self.app = app
        self.now = now
    }

    /// Only for a run that is still to come, so every health rule has already had its say.
    private var run: PlannedRun? {
        guard case .run(let run) = app.guidance?.activity, !app.state.profile.hasStamp(on: app.today) else { return nil }
        return run
    }
    private var advisor: HeatAdvisor { HeatAdvisor(settings: app.state.engine.settings) }
    public var advice: HeatAdvice? {
        // Indoors, the weather outside doesn't matter.
        guard let run, !app.state.log.onTreadmill(run), let forecast = app.forecast else { return nil }
        return advisor.advice(forecast, minutes: run.totalMinutes, now: now())
    }
    public var credit: WeatherCredit? { app.forecast?.credit }

    /// Asked once, after the first run, so a new runner isn't met with one more question.
    public var canOffer: Bool { run != nil && !app.usesTreadmill && app.state.log.usesWeather == nil && !app.state.log.results.isEmpty }

    /// The line on Today.
    public var line: String? {
        guard let run, let advice else { return nil }
        let feels = "It feels like \(Self.temperature(advice.feelsLike))."
        let cooler = advice.coolerStart.map { "Wait until \(Self.time($0)), when it's cooler" }
        if run.race?.isRace == true {
            switch advice.level {
            case .mild: return nil
            case .warm, .hot: return "\(feels) Start slower than you planned, and don't chase a time today."
            case .tooHot: return "\(feels) That's dangerous heat for a race. Follow the organizers, and know that not starting is a good decision too."
            }
        }
        switch advice.level {
        case .mild:
            return advice.hotFrom.map { "Start before \(Self.time($0)) if you can. Later it will feel like \(Self.temperature(advice.peak))." }
        case .warm:
            return "\(feels) Start slower than usual. A higher heart rate is normal today." + (advice.hotFrom.map { " It gets hotter from \(Self.time($0))." } ?? "")
        case .hot where run.style == .faster:
            return "\(feels) That's too warm for hard repeats. \(cooler ?? "Save them for a cooler day"), or rest today and keep your place."
        case .hot:
            return "\(feels) \(cooler ?? "Go slower and walk often"), or use a treadmill somewhere cool."
        case .tooHot:
            return "\(feels) That's too hot to run outside. \(cooler ?? "Use a treadmill somewhere cool")\(cooler == nil ? "" : ", use a treadmill"), or rest today. Your plan will wait."
        }
    }

    /// Replaces "Good day to run", which would argue with the note below it.
    public var kicker: String? {
        switch advice?.level {
        case .tooHot: "Too hot outside right now"
        case .hot: "Mind the heat"
        case .warm, .mild, nil: nil
        }
    }

    public var title: String {
        switch advice?.level {
        case .tooHot: "Too hot outside"
        case .hot: "A hot day to run"
        case .warm: "A warm day to run"
        case .mild, nil: "Beat the heat"
        }
    }

    /// The rest of today's running hours.
    public var hours: [HourRow] {
        guard let forecast = app.forecast else { return [] }
        let now = now(), calendar = Calendar.current
        let left = forecast.hours.filter {
            $0.start.addingTimeInterval(3600) > now && calendar.isDate($0.start, inSameDayAs: now)
                && app.state.engine.settings.runHours.contains(calendar.component(.hour, from: $0.start))
        }
        let values = left.map(\.conditions.feelsLike)
        guard let low = values.min(), let high = values.max() else { return [] }
        return left.map { hour in
            let feels = hour.conditions.feelsLike
            return HourRow(id: hour.start, time: Self.time(hour.start), feelsLike: Self.temperature(feels), level: advisor.level(feels),
                           share: high - low < 1 ? 0.6 : 0.25 + 0.75 * (feels - low) / (high - low))
        }
    }

    public static let tips = [
        "Slow down until you can talk in full sentences, and take walk breaks before you need them.",
        "Pick shade and light clothes. Bring water, and drink when you're thirsty.",
        "Give yourself one to two weeks to get used to hot weather. Early runs feel the hardest.",
        "Take extra care if you're new to running, older or pregnant, or have a health condition. Your doctor can tell you what is safe.",
    ]
    /// Always shown first on the page.
    public static let warning = "Stop and cool down if you feel dizzy, sick, crampy or have a headache. Get medical help if it doesn't pass within 20 minutes. Call emergency services right away for confusion, fainting or chest pain."
    public static let honesty = "\"Feels like\" is the heat index, worked out by this app from Apple's temperature and humidity. It assumes shade. Full sun can add up to 15°F (8°C), and running makes you hotter still, so the app is more careful than the official limits. Its exact limits are our best guess."
    public static let sources = Source.heat

    // MARK: Settings

    public var statusText: String {
        guard app.state.log.usesWeather == true else { return "Off. Turn it on to hear when it's too hot to run, or when a cooler hour is coming." }
        return switch app.weatherProblem {
        case .notAllowed: "This app can't see your location. You can allow it in the Settings app, under Apps."
        case .unavailable: "The weather couldn't be loaded. The app will try again the next time you open it."
        case nil: "On. Your approximate location goes to Apple to get the forecast, and this app doesn't save it."
        }
    }

    // MARK: Words

    nonisolated static func temperature(_ fahrenheit: Double, us: Bool = Locale.current.measurementSystem == .us) -> String {
        us ? "\(Int(fahrenheit.rounded()))°F" : "\(Int(((fahrenheit - 32) * 5 / 9).rounded()))°C"
    }
    nonisolated static func time(_ date: Date) -> String { date.formatted(.dateTime.hour()) }
}
