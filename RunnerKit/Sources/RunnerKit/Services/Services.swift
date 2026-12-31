import Foundation

/// The outside world, as the core sees it. The app provides the real versions
/// (HealthKit, WorkoutKit, SwiftData) and the tests provide fakes.
public protocol HealthReading: Sendable {
    func requestAccess() async throws
    func history(through date: Date) async throws -> HealthHistory
    /// Heart rate during one run, for its recap.
    func detail(of run: WorkoutRecord) async throws -> RunDetail
    /// Asks for routes on their own, only after the runner turns on route postcards.
    func requestRouteAccess() async throws
    /// Where one run went, or empty when there is no route or no permission.
    func route(of run: WorkoutRecord) async throws -> [RoutePoint]
}

/// Gets the weather where the runner is, after they turn it on.
public protocol WeatherReading: Sendable {
    /// Asks for approximate location the first time.
    func today(_ now: Date) async throws -> DayForecast
}

public enum WeatherProblem: Error, Equatable { case notAllowed, unavailable }

public protocol PlanSending: Sendable {
    func send(_ run: PlannedRun, onTreadmill: Bool) async throws
}

/// Saved data that syncs through iCloud.
@MainActor public protocol ProfileStoring: AnyObject {
    func load() -> RunnerProfile
    func save(_ profile: RunnerProfile)
}

/// Saved data that never leaves the iPhone.
@MainActor public protocol LogStoring: AnyObject {
    func load() -> TrainingLog
    func save(_ log: TrainingLog)
}

/// Passes today's guidance to the widget and the Watch.
@MainActor public protocol SnapshotPublishing: AnyObject {
    func publish(_ snapshot: TodaySnapshot)
}

public enum PlanSendingError: Error, Equatable { case notAllowed, notSupported, failed }
