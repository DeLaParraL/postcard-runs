import Foundation
import Observation

/// "Why did that feel hard?" in the recap of a run the runner called very hard.
@MainActor @Observable
public final class HardRunViewModel {
    public struct Row: Identifiable, Equatable, Sendable {
        public var id: String { title }
        public var symbol: String
        public var title: String
        public var text: String
    }

    public let day: Day
    private let app: AppModel
    public init(day: Day, app: AppModel) {
        self.day = day
        self.app = app
    }

    public var isShown: Bool { app.state.log.results.contains { $0.day == day && $0.feeling == .veryHard } }

    /// Always first in the panel.
    public static let warning = "Chest pain, fainting, an irregular heartbeat or breathlessness that scared you isn't just a tough run. Stop exercising and get medical help."
    public var canReportProblem: Bool { day == app.today }
    /// While a health warning is showing, the app doesn't explain a run away.
    private var isPaused: Bool { [.getHelp, .seeDoctor].contains(app.guidance?.activity.kind) }

    /// The same run the recap shows. Outdoor weather says nothing about a treadmill.
    private var isIndoor: Bool { app.state.history.workouts(.run, from: day, through: day).max { $0.minutes < $1.minutes }?.isIndoor == true }

    /// The Watch's own record comes first. Today's forecast fills in when it has none.
    private func conditions(_ detail: RunDetail?) -> Conditions? {
        guard let detail, !isIndoor else { return nil }
        if let recorded = detail.conditions { return recorded }
        return detail.middle.flatMap { app.forecast?.hour(at: $0)?.conditions }
    }
    /// Apple's credit is needed only when the panel shows heat from the forecast.
    public func credit(_ detail: RunDetail?) -> WeatherCredit? {
        guard detail?.conditions == nil, reasons(detail).contains(where: { if case .heat = $0 { true } else { false } }) else { return nil }
        return app.forecast?.credit
    }

    private func reasons(_ detail: RunDetail?) -> [HardRunReason] {
        isPaused ? [] : app.state.hardRunReasons(on: day, conditions: conditions(detail))
    }

    public func rows(_ detail: RunDetail?) -> [Row] { reasons(detail).map(Self.row) }

    public func summary(_ detail: RunDetail?) -> String? {
        if isPaused { return nil }
        return switch reasons(detail).count {
        case 0: "Nothing the app can see stands out. Hills, stress, a skipped meal or a fast start can all do it, and some runs feel hard for no clear reason."
        case 1: "One thing may have played a part. One tough run says very little about your fitness."
        default: "A few things may have added up. One tough run says very little about your fitness."
        }
    }

    /// What the app couldn't look at, so a missing reason isn't read as "that was fine".
    public func missing(_ detail: RunDetail?) -> String? {
        if isPaused { return nil }
        var parts: [String] = []
        if app.state.history.sleepHours[day] == nil, app.state.log.sleptEnough[day] == nil { parts.append("sleep") }
        if !isIndoor, conditions(detail) == nil { parts.append("weather") }
        return parts.isEmpty ? nil : "There's no \(parts.joined(separator: " or ")) information for this run."
    }

    private static func row(_ reason: HardRunReason) -> Row {
        switch reason {
        case .heat(let feels):
            Row(symbol: "sun.max.fill", title: "It felt like \(HeatViewModel.temperature(feels))",
                text: "In the heat, your heart also sends blood to your skin to cool you down. The same pace takes more work. A cooler hour or a slower pace helps.")
        case .shortSleep(let hours):
            Row(symbol: "bed.double.fill", title: hours.map { "You slept \(Wording.hours($0))" } ?? "You had a short night",
                text: "After too little sleep, the same effort tends to feel harder, even when your legs are fine.")
        case .ranDayBefore:
            Row(symbol: "figure.run", title: "You also ran the day before", text: "Your legs were probably still recovering. A day between runs gives them time.")
        case .activeDayBefore(let minutes, let usual):
            Row(symbol: "figure.walk", title: "The day before was a busy one",
                text: "You had \(Wording.minutes(minutes)) of exercise, and your usual is about \(Int(usual.rounded())). All movement counts, not only running.")
        case .bigWeek(let minutes, let usual):
            Row(symbol: "calendar", title: "It was a big week of running",
                text: "You ran for \(Wording.minutes(minutes)) in seven days, and your usual week is about \(Int(usual.rounded())). Tired legs are normal after that.")
        case .raisedRestingHeartRate(let rate, let usual):
            Row(symbol: "heart.fill", title: "Your resting heart rate was up",
                text: "It was \(Int(rate.rounded())) the day before, and your usual is about \(Int(usual.rounded())). That can mean your body was tired, stressed or fighting something off.")
        case .headCold:
            Row(symbol: "facemask.fill", title: "You had a cold", text: "Your body was busy getting better. Keep things gentle until you feel well.")
        case .hardByDesign:
            Row(symbol: "bolt.fill", title: "This one was meant to be hard", text: "Strong repeats should feel like a 7 or 8 out of 10. If you had nothing left, ease off a little next time.")
        case .backAfterBreak(let days):
            Row(symbol: "arrow.uturn.backward", title: "It was your first run in \(days) days", text: "The first run back often feels harder than you expect. That passes.")
        }
    }
}
