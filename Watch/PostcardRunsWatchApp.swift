import RunnerKit
import SwiftUI
import WatchConnectivity

@main
struct PostcardRunsWatchApp: App {
    @State private var model = WatchModel()

    var body: some Scene {
        WindowGroup { WatchTodayView(model: model) }
    }
}

/// Keeps the last plan the iPhone sent, so the Watch works when the iPhone isn't nearby.
@MainActor @Observable
final class WatchModel {
    private(set) var snapshot: TodaySnapshot?
    var errorMessage: String?
    @ObservationIgnored private let link = PhoneLink()

    init() {
        #if DEBUG && targetEnvironment(simulator)
        snapshot = TodaySnapshot(day: Day(Date()), title: "Run and walk", detail: "30 minutes", kind: .run, run: RunPlanner.runWalkPlan[0], stamps: 3, isDone: false)
        #else
        if let data = UserDefaults.standard.data(forKey: "today") { read(data) }
        link.start { data in Task { @MainActor [weak self] in self?.read(data) } }
        #endif
    }

    func openWorkout() async {
        guard let run = snapshot?.current(on: Day(Date())).run else { return }
        do {
            try await WorkoutPlanBuilder.plan(for: run).openInWorkoutApp()
        } catch {
            errorMessage = "The Workout app couldn't open this plan. Try sending it from your iPhone."
        }
    }

    private func read(_ data: Data) {
        guard let new = try? JSONDecoder().decode(TodaySnapshot.self, from: data) else { return }
        snapshot = new
        UserDefaults.standard.set(data, forKey: "today")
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
