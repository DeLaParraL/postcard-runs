import CoreData
import RunnerKit
import SwiftData
import SwiftUI

@main
struct PostcardRunsApp: App {
    @State private var setup = AppSetup()
    /// True until the opening picture has played. This only happens when the app starts fresh.
    @State private var isOpening = true
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            ZStack {
                RootView(app: setup.app, isOpening: isOpening)
                    .id(ObjectIdentifier(setup.app))
                    .environment(setup)
                if isOpening {
                    OpeningView { withAnimation(.easeOut(duration: OpeningTimeline.fadeOut)) { isOpening = false } }
                        .transition(.opacity)
                        .zIndex(1)
                }
            }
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
    private(set) var app: AppModel
    /// Set when the app runs on sample data, so debug buttons can pretend to be a Watch.
    private(set) var sample: SampleServices?
    private(set) var sampleData = SampleData.experiencedRunner

    init() {
        #if DEBUG && targetEnvironment(simulator)
        // The Simulator has no Watch data. Pick a runner with the launch argument "-sample weekNine".
        let name = UserDefaults.standard.string(forKey: "sample") ?? ""
        let chosen = SampleData(rawValue: name) ?? .experiencedRunner
        let services = SampleServices(chosen)
        sampleData = chosen
        // "-heat 96" turns weather on with that day's high, in Fahrenheit.
        let high = UserDefaults.standard.double(forKey: "heat")
        if high > 0 {
            services.high = high
            services.log.usesWeather = true
            services.runConditions = Conditions(celsius: (high - 32) * 5 / 9, humidity: 0.5)
        }
        sample = services
        app = services.makeApp()
        openForScreenshot(UserDefaults.standard.string(forKey: "open"))
        #else
        sample = nil
        let health = HealthKitReader()
        let container: ModelContainer
        do { container = try ProfileStore.makeContainer() } catch { fatalError("Saved data couldn't be opened: \(error)") }
        let app = AppModel(health: health, planSender: WatchPlanSender(), profileStore: ProfileStore(container: container),
                           logStore: LogStore(), publisher: SnapshotPublisher(), weather: WeatherReader())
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
    /// Starts over as a different made-up runner.
    func use(_ data: SampleData) {
        let services = SampleServices(data)
        (sampleData, sample, app) = (data, services, services.makeApp())
    }

    private func setUp(_ goal: Goal) async {
        app.choose(goal)
        app.tellAbout(AboutRunner(birthYear: 1990))
        app.finishScreening(needsDoctor: false)
        await app.chooseHealth(true)
    }

    /// The launch argument "-open lesson" goes straight to one screen, for screenshots.
    private func openForScreenshot(_ name: String?) {
        guard let name else { return }
        Task {
            await app.refresh()
            if UserDefaults.standard.bool(forKey: "treadmill") { app.setUsesTreadmill(true) }
            switch name {
            case "about": app.choose(.tenK)
            case "screening", "health":
                app.choose(.tenK)
                app.tellAbout(AboutRunner(birthYear: 1990))
                if name == "health" { app.finishScreening(needsDoctor: false) }
            case "start":
                await setUp(sampleData == .experiencedRunner ? .halfMarathon : .firstFiveK)
            case "today", "path", "getReadyToday":
                await setUp(.marathon)
                if let start = app.startingPoint { StartingPointViewModel(start: start, app: app).begin(.suggested) }
                if name == "today" { app.sheet = nil }
                if name == "getReadyToday" { app.sheet = .getReady }
            case "checkIn": app.sheet = .checkIn
            case "lesson": app.sheet = .lesson(id: app.todaysLesson.id)
            case "planSent":
                await app.answer(.great)
                await app.sendToWatch()
            case "rest": app.restToday()
            case "restDone", "gold":
                app.restToday()
                app.dismissReward()
                if name == "gold" { app.finishLesson("rest-day") }
            case "refuel":
                sample?.recordRun(minutes: 30)
                await app.refresh()
                app.finishRun(finishedEveryPart: true, feeling: .good)
                while !app.rewards.isEmpty { app.dismissReward() }
                app.sheet = nil
            case "recap":
                sample?.recordRun(minutes: 40)
                await app.refresh()
                app.finishRun(finishedEveryPart: true, feeling: .good)
                while !app.rewards.isEmpty { app.dismissReward() }
            case "hardRun":
                sample?.recordRun(minutes: 30)
                sample?.health.sleepHours[app.today] = 5.4
                await app.refresh()
                app.finishRun(finishedEveryPart: true, feeling: .veryHard)
                while !app.rewards.isEmpty { app.dismissReward() }
            case "support": app.openSupport()
            case "shoes": app.sheet = .shoes
            case "race": app.sheet = .race
            case "changeRun": app.sheet = .changeRun
            case "getReady": app.sheet = .getReady
            case "stretch": app.sheet = .stretch
            case "strength": app.sheet = .strength
            case "runsLesson": app.sheet = .lesson(id: "kinds-of-runs")
            case "short": app.changeRun(.shorter(20))
            case "pickups", "play", "hills":
                app.changeRun(RunVariety(rawValue: name).map(RunChange.new))
                await app.answer(.great)
                await app.sendToWatch()
            case "secondHalf":
                app.changeRun(.split)
                sample?.recordRun(minutes: 25)
                await app.refresh()
            case "raceFinish":
                app.finishRun(finishedEveryPart: true, feeling: .good)
                // Skip ahead to the race postcard.
                while let reward = app.rewards.first {
                    if case .postcard(let card) = reward, card.isRace { break }
                    app.dismissReward()
                }
            case "refuelLesson": app.sheet = .lesson(id: "refuel")
            case "vo2Lesson": app.sheet = .lesson(id: "vo2-max")
            case "coolDownLesson": app.sheet = .lesson(id: "cool-down")
            case "zonesLesson": app.sheet = .lesson(id: "heart-zones")
            case "breathLesson": app.sheet = .lesson(id: "breath-work")
            case "buildLesson": app.sheet = .lesson(id: "build-vo2-max")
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
