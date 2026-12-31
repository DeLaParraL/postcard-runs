import Foundation
import Observation

/// Kind words, one practical step, and a way to reach a person. It doesn't diagnose or treat anything.
@MainActor @Observable
public final class SupportViewModel {
    public enum Topic: String, CaseIterable, Identifiable, Sendable {
        case slow, missed, notFun, hardTime
        public var id: String { rawValue }
        public var name: String {
            switch self {
            case .slow: "I'm not improving as fast as I hoped"
            case .missed: "I've missed some runs"
            case .notFun: "I'm not enjoying it"
            case .hardTime: "I'm having a hard time in general"
            }
        }
    }

    private let app: AppModel
    public init(app: AppModel) { self.app = app }

    private var runDays: Set<Day> {
        DayContext(today: app.today, profile: app.state.profile, log: app.state.log, history: app.state.history).runDays
    }

    /// Something true about what they have done, never a comparison with other people.
    public var fact: String {
        let recent = runDays.filter { $0 > app.today.adding(-28) }.count
        if recent >= 2 { return "You've run \(recent) times in the past four weeks." }
        if runDays.count >= 2 { return "You've gone out for \(runDays.count) runs so far." }
        return "You decided to start, and that counts."
    }

    public func message(for reason: SupportReason) -> String {
        switch reason {
        case .toughRuns: "Your last few runs were tough. That happens to every runner, and it doesn't mean you're going backward."
        case .longGap: "It's been a little while, and that's okay. Your stamps and postcards are all still here."
        case .plateau: "\(fact) That counts, even when your longest run stays the same."
        }
    }

    public func title(for topic: Topic) -> String {
        switch topic {
        case .slow: "Progress isn't a straight line"
        case .missed: "Missing runs is part of running"
        case .notFun: "It's allowed to feel easier"
        case .hardTime: "You don't have to handle it alone"
        }
    }

    public func paragraphs(for topic: Topic) -> [String] {
        switch topic {
        case .slow: ["\(fact) Your body can be adapting for weeks before a number moves.",
                     "Try being as kind to yourself as you would be to a friend. In one survey, people who did that after an exercise setback also tended to go back to their goal."]
        case .missed: ["Life gets busy, and nothing here is taken away when you miss a day. \(fact)",
                       "You don't need to catch up. One easy run is enough to be back."]
        case .notFun: ["Slow right down, bring music or a friend, or take a new route. Runs don't have to be hard to help.",
                       "If your goal doesn't fit anymore, you can change it in settings at any time and keep your stamps."]
        case .hardTime: ["Running can lift your mood, but it isn't meant to carry everything. It's okay to put the plan down for a while.",
                         "Talking to someone you trust, or to a doctor or counselor, can really help."]
        }
    }

    public func offersEasierWeek(for topic: Topic) -> Bool {
        topic != .hardTime && !app.state.isEasierWeek(today: app.today) && !app.state.log.needsDoctor
    }
}
