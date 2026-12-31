import CoreData
import RunnerKit
import SwiftData
import SwiftUI

@main
struct PostcardRunsApp: App {
    @State private var setup = AppSetup()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView(app: setup.app)
                .environment(setup)
                .preferredColorScheme(.dark)
                .tint(Theme.teal)
        }
        .onChange(of: phase, initial: true) { _, phase in
            // Every return to the app checks for a new day and new workouts.
            if phase == .active { Task { await setup.app.refresh() } }
        }
    }
}

/// Builds the app from its parts. This is the only place that chooses between
/// the real services and the made-up ones.
@MainActor @Observable
final class AppSetup {
    let app: AppModel
    /// Set when the app runs on sample data, so debug buttons can pretend to be a Watch.
    let sample: SampleServices?

    init() {
        #if DEBUG && targetEnvironment(simulator)
        // The Simulator has no Watch data. Pick a runner with the launch argument "-sample weekNine".
        let name = UserDefaults.standard.string(forKey: "sample") ?? ""
        let services = SampleServices(SampleData(rawValue: name) ?? .firstDay)
        sample = services
        app = services.makeApp()
        openForScreenshot(UserDefaults.standard.string(forKey: "open"))
        #else
        sample = nil
        let health = HealthKitReader()
        let container: ModelContainer
        do { container = try ProfileStore.makeContainer() } catch { fatalError("Saved data couldn't be opened: \(error)") }
        let app = AppModel(health: health, planSender: WatchPlanSender(), profileStore: ProfileStore(container: container),
                           logStore: LogStore(), publisher: SnapshotPublisher())
        self.app = app
        health.watchForWorkouts { Task { @MainActor in await app.refresh() } }
        // Fires when iCloud brings in changes from another device.
        syncTask = Task { @MainActor in
            for await _ in NotificationCenter.default.notifications(named: .NSPersistentStoreRemoteChange).map({ _ in () }) {
                app.reloadProfile()
            }
        }
        #endif
    }

    #if DEBUG && targetEnvironment(simulator)
    /// The launch argument "-open lesson" goes straight to one screen, for screenshots.
    private func openForScreenshot(_ name: String?) {
        guard let name else { return }
        Task {
            await app.refresh()
            switch name {
            case "checkIn": app.sheet = .checkIn
            case "lesson": app.sheet = .lesson(id: app.todaysLesson.id)
            case "planSent":
                await app.answer(.great)
                await app.sendToWatch()
            case "feedback", "stamp":
                sample?.recordRun(minutes: 30)
                await app.refresh()
                if name == "stamp" { app.finishRun(finishedEveryPart: true, feeling: .good) }
            default: break
            }
        }
    }
    #endif

    @ObservationIgnored private var syncTask: Task<Void, Never>?
}
