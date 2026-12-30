import Foundation
import Observation

/// Turns the runner's state into exactly what the Today screen shows. It makes no health decisions.
@MainActor @Observable
public final class TodayViewModel {
    public enum Scene: String, Sendable { case run = "scene-run", rest = "scene-rest", morning = "scene-morning" }
    public enum MainAction: Equatable, Sendable { case sendToWatch, startLesson, confirmDoctor, none }

    public struct Number: Identifiable, Equatable, Sendable {
        public var id: String { name }
        public var name: String
        public var value: String
        public var note: String
        public var trend: [Double]
    }

    public struct Factor: Identifiable, Equatable, Sendable {
        public var id: String { name }
        public var name: String
        public var value: String
        public var explanation: String
        public var isWarning = false
    }

    private let app: AppModel
    public init(app: AppModel) { self.app = app }

    private var state: RunnerState { app.state }
    private var activity: Activity { app.guidance?.activity ?? .rest }

    public var isLoading: Bool { app.guidance == nil }
    public var isDone: Bool { state.profile.hasStamp(on: app.today) || activity == .done }
    public var kicker: String { Wording.kicker(activity) }
    public var title: String { Wording.title(activity) }
    public var reason: String { app.guidance?.reason ?? "" }

    public var scene: Scene {
        switch activity {
        case .rest, .getHelp, .seeDoctor: .rest
        case .walk, .strength: .morning
        case .run, .done: .run
        }
    }

    public var plan: [Segment] {
        guard case .run(let run) = activity, !isDone else { return [] }
        return run.segments
    }
    public var planSteps: [String] {
        guard case .run(let run) = activity, !isDone else { return [] }
        return ["Warm up with a \(Int(run.warmup)) minute walk"] + run.steps
    }

    public var mainAction: MainAction {
        switch activity {
        case .seeDoctor: return .confirmDoctor
        case .getHelp, .done: return state.lessonEarnsStamp(today: app.today) ? .startLesson : .none
        case .run: return isDone ? .none : .sendToWatch
        case .rest, .walk, .strength: return isDone ? .none : .startLesson
        }
    }

    public var canRunAnyway: Bool { !isDone && app.guidance?.canChooseRun == true }
    public var asksHowYouFeel: Bool { !isDone && state.log.checkIns[app.today] == nil }
    public var asksAboutSleep: Bool {
        !isDone && state.history.sleepHours[app.today] == nil && state.log.sleptEnough[app.today] == nil
    }

    /// How to earn today's stamp, for the days with more than one way.
    public var stampHint: String? {
        guard !isDone else { return nil }
        return switch activity {
        case .walk, .strength: "Do it with your Watch or finish a short lesson. Either one earns today's stamp."
        default: nil
        }
    }

    public var doctorNote: String? {
        app.guidance?.suggestsDoctor == true
            ? "Your numbers have been off for five days. If you feel unwell, it's worth talking to a doctor." : nil
    }

    public var doneText: String {
        switch state.profile.stamps.last?.source {
        case .run where state.profile.hasStamp(on: app.today): "Your run earned a stamp. Recovery is when your body adapts."
        case .lesson where state.profile.hasStamp(on: app.today): "Your lesson earned a stamp. Rest well."
        case .walk where state.profile.hasStamp(on: app.today): "Your walk earned a stamp. Easy days count."
        case .strength where state.profile.hasStamp(on: app.today): "Your strength work earned a stamp."
        default: "Recovery is when your body adapts."
        }
    }

    // MARK: Stamps and goal

    public var stampsFilled: Int {
        let onCard = state.profile.stampsOnCard
        return onCard == 0 && state.profile.hasStamp(on: app.today) ? RunnerProfile.stampsPerPostcard : onCard
    }
    public var stampLabel: String { "\(stampsFilled) of \(RunnerProfile.stampsPerPostcard) stamps" }
    public var postcardName: String {
        stampsFilled == RunnerProfile.stampsPerPostcard
            ? PostcardCatalog.stampCard(set: state.profile.stamps.count / RunnerProfile.stampsPerPostcard - 1).name
            : state.profile.cardInProgress.name
    }
    public var goalName: String { state.profile.goal?.name ?? "" }
    public var goalProgress: String { GoalProgress.line(state, today: app.today) }

    // MARK: Numbers that appear as the runner grows

    public var showsNumbers: Bool { state.showsNumbers }
    public var showsNumbersNote: Bool { showsNumbers && !state.profile.hasSeenNumbersNote }

    public var numbers: [Number] {
        let week = (0..<7).reversed().map { app.today.adding(-$0) }
        var result: [Number] = []
        if let hours = state.history.sleepHours[app.today] {
            result.append(Number(name: "Sleep", value: Wording.hours(hours), note: hours > state.engine.settings.shortSleepHours ? "Enough" : "Short",
                                 trend: week.compactMap { state.history.sleepHours[$0] }))
        }
        if let rate = state.history.restingHeartRate[app.today.adding(-1)] {
            let usual = state.engine.recovery.usualRestingHeartRate(state.history, today: app.today)
            result.append(Number(name: "Resting heart", value: "\(Int(rate.rounded()))", note: usual.map { "Usual is \(Int($0.rounded()))" } ?? "Learning your usual",
                                 trend: week.compactMap { state.history.restingHeartRate[$0] }))
        }
        if state.log.longestNonstop > 0 {
            result.append(Number(name: "Longest run", value: "\(Int(state.log.longestNonstop)) min", note: "Without stopping",
                                 trend: state.log.results.suffix(7).map(\.nonstopMinutes)))
        }
        return result
    }

    // MARK: See why

    public var whyTitle: String {
        switch activity {
        case .run: "Why this run"
        case .rest: "Why you should rest"
        case .walk: "Why a walk"
        case .strength: "Why strength"
        case .done: "Why you're done"
        case .getHelp, .seeDoctor: "Why your plan is on hold"
        }
    }

    public var factors: [Factor] {
        let signs = app.guidance?.signs ?? [], history = state.history, today = app.today
        var list: [Factor] = []
        if let checkIn = state.log.checkIns[today] {
            list.append(Factor(name: "How you feel", value: CheckIn.everyday.contains(checkIn) ? checkIn.name : "Not well",
                               explanation: "Only you can tell the app about soreness, pain or illness.",
                               isWarning: ![.great, .okay].contains(checkIn)))
        }
        if let hours = history.sleepHours[today] {
            let short = signs.contains(.sleep) || signs.contains(.veryShortSleep)
            list.append(Factor(name: "Sleep", value: Wording.hours(hours),
                               explanation: short ? "Six hours or less makes a run feel harder." : "More than six hours, so sleep isn't holding you back.", isWarning: short))
        } else {
            list.append(Factor(name: "Sleep", value: signs.contains(.sleep) ? "Short" : "No data",
                               explanation: "No sleep data was found. Wear your Watch to bed, or check that this app can read Sleep in the Health app.", isWarning: signs.contains(.sleep)))
        }
        if let rate = history.restingHeartRate[today.adding(-1)] {
            if let usual = state.engine.recovery.usualRestingHeartRate(history, today: today) {
                let high = signs.contains(.restingHeartRate)
                list.append(Factor(name: "Resting heart rate", value: "\(Int(rate.rounded()))",
                                   explanation: "Your usual is \(Int(usual.rounded())). " + (high ? "A higher number can mean your body is still working to recover." : "Yesterday was close to it."), isWarning: high))
            } else {
                list.append(Factor(name: "Resting heart rate", value: "Learning", explanation: "Still learning your usual. It takes about two weeks of wearing your Watch."))
            }
        }
        if signs.contains(.heartRateVariability) {
            list.append(Factor(name: "Heart rate variability", value: "Low", explanation: "This week's average is below your usual range. It is a noisy number, so it never decides alone.", isWarning: true))
        }
        let context = DayContext(today: today, profile: state.profile, log: state.log, history: history)
        if let since = context.daysSinceRun {
            list.append(Factor(name: "Last run", value: since == 1 ? "Yesterday" : "\(since) days ago",
                               explanation: state.profile.stage < .build ? "New runners do better with a day between runs." : "A day off follows every faster or longer run."))
        }
        list.append(Factor(name: "Fitness level", value: state.profile.stage.name, explanation: state.profile.stage.summary))
        if let goal = state.profile.goal {
            let explanation = switch activity {
            case .run(let run) where run.style.isHard: "This week's harder run is chosen for this goal."
            case .run: "Easy runs are the base for this goal."
            default: "A day without running doesn't set you back."
            }
            list.append(Factor(name: "Goal", value: goal.name, explanation: explanation))
        }
        return list
    }
}

enum GoalProgress {
    static func line(_ state: RunnerState, today: Day) -> String {
        switch state.profile.goal {
        case .firstFiveK:
            let longest = state.log.longestNonstop
            return longest > 0 ? "Longest run so far: \(Wording.minutes(longest))" : "Your first run sets the starting point"
        case .getFitter:
            let trend = FitnessTrend(readings: state.history.vo2Max, today: today, settings: state.engine.settings)
            return trend == .noReadings ? "Fitness score: a few more outdoor runs needed" : "Fitness score: \(trend.headline)"
        case .runFarther:
            let farthest = state.history.workouts.filter { $0.kind == .run }.compactMap(\.kilometers).max()
            return farthest.map { "Longest distance: \(String(format: "%.1f", $0)) km" } ?? "Your first outdoor run sets the starting point"
        case .stayActive:
            let minutes = (0..<7).compactMap { state.history.activeMinutes[today.adding(-$0)] }.reduce(0, +)
            return "Active in the past 7 days: \(Int(minutes)) of 150 minutes"
        case nil:
            return ""
        }
    }
}
