import Foundation
import Observation

/// The page for changing today's run: less time, something gentler, or a new kind.
@MainActor @Observable
public final class ChangeRunViewModel {
    public struct Option: Identifiable, Equatable, Sendable {
        public var id: String { title }
        public var change: RunChange
        public var title: String
        public var detail: String
        public var symbol: String
    }

    private let app: AppModel
    public init(app: AppModel) { self.app = app }

    private var state: RunnerState { app.state }
    private var planned: PlannedRun? { state.changeableRun(today: app.today) }

    public var current: RunChange? { app.guidance?.change }
    public var plannedLine: String? { planned.map { "Planned: \($0.name.lowercased()), \($0.totalMinutes) minutes with the walks" } }

    public var shorter: [Option] {
        state.shorterOptions(today: app.today).map {
            Option(change: .shorter($0), title: "I have \($0) minutes", detail: "Walks included", symbol: "timer")
        }
    }

    public var gentler: [Option] {
        guard let planned else { return [] }
        var options: [Option] = []
        if case .run(let run) = state.activity(.easier, instead: planned) {
            options.append(Option(change: .easier, title: "Make it easier", detail: "\(run.totalMinutes) minutes, all at an easy pace", symbol: "leaf.fill"))
        }
        options.append(Option(change: .walk, title: "Walk instead", detail: "20 minutes or more", symbol: "figure.walk"))
        if case .run(let half) = state.activity(.split, instead: planned) {
            options.append(Option(change: .split, title: "Split it in two", detail: "\(half.totalMinutes) minutes now, and the same again later today", symbol: "square.split.2x1.fill"))
        }
        return options
    }

    public var new: [Option] {
        state.varieties(today: app.today).map { Option(change: .new($0), title: $0.name, detail: $0.summary, symbol: $0.symbol) }
    }

    /// Why no new kinds are listed, so an empty space never looks like a mistake.
    public var newNote: String? {
        guard new.isEmpty else { return nil }
        if !state.canRunThirty || state.profile.stage == .runWalk { return "Pickups, play runs and gentle hills open up once you can run 30 minutes without stopping." }
        if app.usesTreadmill { return "Pickups, play runs and gentle hills are made for outdoors. Switch to outdoors to see them." }
        return "Pickups, play runs and gentle hills take the place of an easy run, about once a week, when you're well rested. Today's run is a better fit as it is."
    }
}
