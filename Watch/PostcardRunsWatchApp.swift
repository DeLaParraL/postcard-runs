import RunnerKit
import SwiftUI
import WatchConnectivity
import WatchKit

@main
struct PostcardRunsWatchApp: App {
    @WKApplicationDelegateAdaptor private var delegate: WatchDelegate

    var body: some Scene {
        WindowGroup { WatchTodayView(model: delegate.model) }
    }
}

/// watchOS tells the delegate, not SwiftUI, when a run needs picking up after a crash.
@MainActor final class WatchDelegate: NSObject, WKApplicationDelegate {
    let model = WatchModel()

    func handleActiveWorkoutRecovery() {
        Task { await model.recorder.recover() }
    }
}

/// Keeps the last plan the iPhone sent, so the Watch works when the iPhone isn't nearby.
@MainActor @Observable
final class WatchModel {
    private(set) var snapshot: TodaySnapshot?
    var errorMessage: String?
    let recorder = RunRecorder()
    /// Starts as the choice made on the iPhone, and can be switched here just before the run.
    var onTreadmill = false
    @ObservationIgnored private let link = PhoneLink()

    init() {
        #if DEBUG && targetEnvironment(simulator)
        var sample = TodaySnapshot(day: Day(Date()), title: "Run and walk", detail: "30 minutes", kind: .run, run: RunPlanner.runWalkPlan[0], stamps: 3, isDone: false)
        sample.watch = WatchGuide(edges: PracticeRun.edges)
        snapshot = sample
        // "-zone easy" opens the practice run at that point, for pictures.
        switch UserDefaults.standard.string(forKey: "zone") {
        case "easy": recorder.practice(from: 110, isFrozen: true)
        case "easeOff": recorder.practice(from: 185, isFrozen: true)
        case "walk": recorder.practice(from: 260, isFrozen: true)
        case "moves": recorder.practice(RunPlanner.runWalkPlan[0], from: 215, isFrozen: true)
        case "feel": recorder.practice(from: 110, edges: nil, isFrozen: true)
        default: break
        }
        #else
        if let data = WatchStore.read(.today) { read(data) }
        link.start { data in Task { @MainActor [weak self] in self?.read(data) } }
        #endif
    }

    func startRun() async {
        guard let today = snapshot?.current(on: Day(Date())), let run = today.run else { return }
        await recorder.start(run, edges: today.watch?.edges, onTreadmill: onTreadmill, recordsRoute: today.watch?.recordsRoute == true)
        if case .failed(let reason) = recorder.phase, !recorder.isOnScreen {
            errorMessage = reason
            recorder.close()
        }
    }

    func openWorkout() async {
        guard let run = snapshot?.current(on: Day(Date())).run else { return }
        do {
            try await WorkoutPlanBuilder.plan(for: run, onTreadmill: onTreadmill).openInWorkoutApp()
        } catch {
            errorMessage = "The Workout app couldn't open this plan. Try sending it from your iPhone."
        }
    }

    private func read(_ data: Data) {
        guard let new = try? JSONDecoder().decode(TodaySnapshot.self, from: data) else { return }
        if new.day != snapshot?.day || new.onTreadmill != snapshot?.onTreadmill { onTreadmill = new.onTreadmill == true }
        snapshot = new
        WatchStore.write(data, to: .today)
    }
}

final class PhoneLink: NSObject, WCSessionDelegate, @unchecked Sendable {
    private var received: (@Sendable (Data) -> Void)?

    func start(_ received: @escaping @Sendable (Data) -> Void) {
        self.received = received
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
        handle(session.receivedApplicationContext)
    }
    func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) { handle(context) }

    private func handle(_ context: [String: Any]) {
        if let data = context["today"] as? Data { received?(data) }
    }
}
