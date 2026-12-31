import Foundation

/// What distance can say about a pair of shoes. It says when to look at them, never that they are
/// worn out: no study has shown a distance at which shoes start to cause injuries.
public struct ShoeWear: Equatable, Sendable {
    public enum Stage: Sendable { case settled, lookDue, looksFine, pastRange }

    public var kilometers: Double
    public var stage: Stage
    /// True when the app should bring it up, not only show it on the shoe page.
    public var isDue: Bool

    public init(kilometers: Double, checkedAt: Double?, settings: GuidanceSettings = .init()) {
        self.kilometers = kilometers
        isDue = if let checkedAt { kilometers >= max(checkedAt + settings.shoeCheckEvery, settings.shoeFirstCheck) } else { kilometers >= settings.shoeFirstCheck }
        stage = if kilometers >= settings.shoeUsualEnd { .pastRange } else if isDue { .lookDue } else if kilometers >= settings.shoeFirstCheck { .looksFine } else { .settled }
    }
}

extension RunnerState {
    /// Every run the app knows about, with a distance for each.
    public func runsForShoes() -> [ShoeRun] {
        let settings = engine.settings
        let workouts = history.workouts.filter { $0.kind == .run }
        var found = workouts.compactMap { workout -> ShoeRun? in
            // A treadmill or an indoor run can lack a distance, but it still wears the shoes.
            let measured = workout.kilometers.flatMap { $0 >= 0.1 ? $0 : nil }
            let kilometers = measured ?? (workout.minutes >= 5 ? workout.minutes / settings.defaultPace : 0)
            guard kilometers > 0 else { return nil }
            return ShoeRun(id: workout.id, day: workout.day, kilometers: kilometers, isEstimate: measured == nil, isFromHealth: true)
        }
        let days = Set(workouts.map(\.day))
        for result in log.results where !days.contains(result.day) {
            let kilometers = result.kilometers ?? Double(result.run.totalMinutes) / settings.defaultPace
            guard kilometers > 0 else { continue }
            found.append(ShoeRun(id: UUID(), day: result.day, kilometers: kilometers, isEstimate: result.kilometers == nil, isFromHealth: false))
        }
        return found
    }

    public func wear(of shoe: Shoe) -> ShoeWear {
        ShoeWear(kilometers: log.shoes?.kilometers(on: shoe.id) ?? 0, checkedAt: shoe.checkedAt, settings: engine.settings)
    }

    /// The most worn pair that is due a look. One at a time is plenty.
    public var shoeToCheck: Shoe? {
        (log.shoes?.active ?? []).filter { wear(of: $0).isDue }.max { wear(of: $0).kilometers < wear(of: $1).kilometers }
    }
}
