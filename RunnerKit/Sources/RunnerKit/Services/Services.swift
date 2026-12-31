import Foundation

/// The outside world, as the core sees it. The app provides the real versions
/// (HealthKit, WorkoutKit, SwiftData) and the tests provide fakes.
public protocol HealthReading: Sendable {
    func requestAccess() async throws
    func history(through date: Date) async throws -> HealthHistory
    /// Heart rate during one run, for its recap.
    func detail(of run: WorkoutRecord) async throws -> RunDetail
}

public protocol PlanSending: Sendable {
    func send(_ run: PlannedRun) async throws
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
