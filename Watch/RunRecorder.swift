import Foundation
import HealthKit
import Observation
import RunnerKit

/// Records a run with Apple's workout session, which keeps the app alive with the wrist down,
/// and asks the coach once a second what to show and when to tap.
@MainActor @Observable
final class RunRecorder: NSObject {
    enum Phase: Equatable { case idle, starting, running, paused, stretching, saving, saved, failed(String) }

    private(set) var phase = Phase.idle
    private(set) var live: LiveRunViewModel?
    private(set) var kilometers: Double?
    private(set) var isPractice = false
    private(set) var stretch: (move: GuidedMove, left: Double)?
    var isOnScreen: Bool { live != nil }

    @ObservationIgnored private let store = HKHealthStore()
    @ObservationIgnored private var session: HKWorkoutSession?
    @ObservationIgnored private var builder: HKLiveWorkoutBuilder?
    @ObservationIgnored private var route: RouteRecorder?
    @ObservationIgnored private var ticker: Task<Void, Never>?

    /// Enough to pick a run back up if the app stops in the middle of it.
    private struct Saved: Codable {
        var run: PlannedRun
        var edges: [Int]?
        var recordsRoute: Bool?
    }

    // MARK: Starting

    func start(_ run: PlannedRun, edges: [Int]?, onTreadmill: Bool, recordsRoute: Bool) async {
        guard phase == .idle else { return }
        phase = .starting
        isPractice = false
        do {
            let recordsRoute = recordsRoute && !onTreadmill
            var toShare: Set<HKSampleType> = [.workoutType()]
            if recordsRoute { toShare.insert(HKSeriesType.workoutRoute()) }
            try await store.requestAuthorization(toShare: toShare, read: [HKQuantityType(.heartRate), HKQuantityType(.distanceWalkingRunning)])
            guard store.authorizationStatus(for: .workoutType()) == .sharingAuthorized else {
                phase = .failed("To record runs here, allow Workouts for this app: on your Watch, open Settings, then Health, then Apps.")
                return
            }
            let configuration = HKWorkoutConfiguration()
            configuration.activityType = .running
            // Indoors, the Watch counts distance from arm movement instead of GPS.
            configuration.locationType = onTreadmill ? .indoor : .outdoor
            let session = try HKWorkoutSession(healthStore: store, configuration: configuration)
            connect(session, configuration: configuration)
            let now = Date()
            session.startActivity(with: now)
            try await builder?.beginCollection(at: now)
            // The iPhone reads this to give treadmill runs their own postcard.
            if onTreadmill { try await builder?.addMetadata([HKMetadataKeyIndoorWorkout: true]) }
            if let data = try? JSONEncoder().encode(Saved(run: run, edges: edges, recordsRoute: recordsRoute)) { WatchStore.write(data, to: .currentRun) }
            if recordsRoute { recordRoute() }
            begin(run, edges: edges)
        } catch {
            session?.end()
            forgetSession()
            phase = .failed("The run couldn't start. Close any other workout and try again.")
        }
    }

    /// watchOS calls this when the app stopped during a run and has been opened again.
    func recover() async {
        guard phase == .idle, let session = try? await store.recoverActiveWorkoutSession() else { return }
        connect(session, configuration: session.workoutConfiguration)
        let saved = WatchStore.read(.currentRun).flatMap { try? JSONDecoder().decode(Saved.self, from: $0) }
        begin(saved?.run ?? PlannedRun(name: "Run", warmup: 0, blocks: [], cooldown: 0), edges: saved?.edges)
        if saved?.recordsRoute == true { recordRoute() }
        if session.state == .paused { pause() }
    }

    private func recordRoute() {
        route = RouteRecorder(store: store)
        route?.start()
    }

    private func pause() {
        phase = .paused
        route?.isPaused = true
    }

    private func connect(_ session: HKWorkoutSession, configuration: HKWorkoutConfiguration) {
        let builder = session.associatedWorkoutBuilder()
        builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: configuration)
        session.delegate = self
        self.session = session
        self.builder = builder
    }

    private func begin(_ run: PlannedRun, edges: [Int]?) {
        live = LiveRunViewModel(run: run, edges: edges)
        kilometers = nil
        phase = .running
        tick()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                self?.tick()
            }
        }
    }

    private func tick() {
        guard phase == .running, let live, let builder else { return }
        let now = Date()
        let heart = builder.statistics(for: HKQuantityType(.heartRate))
        let rate = heart?.mostRecentQuantity()?.doubleValue(for: .count().unitDivided(by: .minute()))
        let age = heart?.mostRecentQuantityDateInterval().map { now.timeIntervalSince($0.end) } ?? 0
        let meters = builder.statistics(for: HKQuantityType(.distanceWalkingRunning))?.sumQuantity()?.doubleValue(for: .meter())
        if let meters { kilometers = meters / 1000 }
        // The builder leaves pauses out of its elapsed time.
        if let cue = live.update(elapsed: builder.elapsedTime(at: now), rate: rate, age: age) { WristAlert.play(cue) }
    }

    // MARK: Practice

    /// Shows the colors and plays the alerts with made-up numbers. Nothing is recorded.
    func practice(_ run: PlannedRun = PracticeRun.run, from start: Double = 0, edges: [Int]? = PracticeRun.edges, isFrozen: Bool = false) {
        guard phase == .idle else { return }
        isPractice = true
        let live = LiveRunViewModel(run: run, edges: edges)
        self.live = live
        phase = .running
        // Catch up quietly, so a picture can start in the middle.
        for second in stride(from: 0, through: start, by: 1) { _ = live.update(elapsed: second, rate: PracticeRun.rate(at: second)) }
        guard !isFrozen else { return }
        ticker = Task { [weak self] in
            var elapsed = start
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self, !Task.isCancelled else { return }
                guard self.phase == .running else { continue }
                elapsed += PracticeRun.speed
                if let cue = live.update(elapsed: elapsed, rate: PracticeRun.rate(at: elapsed)) { WristAlert.play(cue) }
            }
        }
    }

    // MARK: Pausing and ending

    func togglePause() {
        if isPractice { phase = phase == .paused ? .running : .paused; return }
        if phase == .paused { session?.resume() } else { session?.pause() }
    }

    /// Stretches before saving, while the session is paused. A session that is still open is what
    /// lets the Watch tap with the wrist down, and a pause keeps the stretching out of the run's time.
    func stretchThenSave() {
        guard phase == .running || phase == .paused, !isPractice else { return }
        if phase == .running { session?.pause() }
        phase = .stretching
        route?.isPaused = true
        ticker?.cancel()
        let start = Date()
        stretch = GuidedMove.at(0, in: GuidedMove.stretches)
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self, !Task.isCancelled else { return }
                let next = GuidedMove.at(Date().timeIntervalSince(start), in: GuidedMove.stretches)
                if next?.move != self.stretch?.move { WristAlert.change(next == nil ? nil : .run) }
                self.stretch = next
                if next == nil { return self.save() }
            }
        }
    }

    func save() {
        if isPractice { return close() }
        guard [.running, .paused, .stretching].contains(phase) else { return }
        phase = .saving
        // The rest happens in `finish`, once the session says it has stopped.
        session?.stopActivity(with: Date())
    }

    func discard() {
        guard !isPractice else { return close() }
        route?.discard()
        builder?.discardWorkout()
        session?.end()
        close()
    }

    /// Back to today's plan.
    func close() {
        ticker?.cancel()
        ticker = nil
        live = nil
        stretch = nil
        phase = .idle
        isPractice = false
        forgetSession()
    }

    private func forgetSession() {
        session = nil
        builder = nil
        route = nil
        WatchStore.delete(.currentRun)
    }

    private func finish(at date: Date) async {
        guard let builder, let session else { return }
        ticker?.cancel()
        do {
            try await builder.endCollection(at: date)
            if let workout = try await builder.finishWorkout() { await route?.finish(with: workout) }
            phase = .saved
        } catch {
            phase = .failed("The run couldn't be saved to Apple Health.")
        }
        session.end()
        forgetSession()
    }

    private func sessionChanged(to state: HKWorkoutSessionState, at date: Date) {
        switch state {
        case .running where phase == .paused:
            phase = .running
            route?.isPaused = false
        case .paused where phase == .running: pause()
        case .stopped: Task { await finish(at: date) }
        // Another workout took over, so keep what this run recorded.
        case .ended where [.running, .paused, .stretching].contains(phase): Task { await finish(at: date) }
        default: break
        }
    }

    private func sessionFailed() {
        guard isOnScreen, phase != .saved else { return }
        ticker?.cancel()
        route?.discard()
        phase = .failed("The run stopped unexpectedly. Another workout may have started.")
        forgetSession()
    }
}

// HealthKit calls these on its own queue, so each one hops back to the main actor.
extension RunRecorder: HKWorkoutSessionDelegate {
    nonisolated func workoutSession(_ session: HKWorkoutSession, didChangeTo state: HKWorkoutSessionState, from old: HKWorkoutSessionState, date: Date) {
        Task { @MainActor in self.sessionChanged(to: state, at: date) }
    }
    nonisolated func workoutSession(_ session: HKWorkoutSession, didFailWithError error: any Error) {
        Task { @MainActor in self.sessionFailed() }
    }
}
