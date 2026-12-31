import CoreLocation
import HealthKit

/// Collects where an outdoor run went and saves it with the workout in Apple Health, as Apple's own app does.
/// It only exists for runners who turned on route postcards. Without location access the run simply has no route.
@MainActor final class RouteRecorder: NSObject {
    private let manager = CLLocationManager()
    private let builder: HKWorkoutRouteBuilder
    /// Off during pauses and stretches, so standing around doesn't draw a tangle.
    var isPaused = false
    private var hasPlaces = false
    /// Each batch waits for the one before it, so the route stays in order and nothing is lost at the end.
    private var saving: Task<Void, Never>?

    init(store: HKHealthStore) {
        builder = HKWorkoutRouteBuilder(healthStore: store, device: nil)
        super.init()
        manager.delegate = self
        manager.activityType = .fitness
        manager.desiredAccuracy = kCLLocationAccuracyBest
        // The run goes on with the wrist down.
        manager.allowsBackgroundLocationUpdates = true
    }

    func start() {
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
        manager.startUpdatingLocation()
    }

    func finish(with workout: HKWorkout) async {
        manager.stopUpdatingLocation()
        await saving?.value
        guard hasPlaces else { return builder.discard() }
        // The run itself is already saved, so a missing route is no reason to worry the runner.
        _ = try? await builder.finishRoute(with: workout, metadata: nil)
    }

    func discard() {
        manager.stopUpdatingLocation()
        builder.discard()
    }

    private func add(_ places: [CLLocation]) {
        // Apple advises leaving out anything less exact than 50 meters. A negative number means it isn't valid.
        let good = places.filter { (0...50).contains($0.horizontalAccuracy) }
        guard !isPaused, !good.isEmpty else { return }
        hasPlaces = true
        let last = saving
        saving = Task { [builder] in
            await last?.value
            try? await builder.insertRouteData(good)
        }
    }
}

extension RouteRecorder: CLLocationManagerDelegate {
    // Core Location calls back on the thread that made the manager, which is the main one.
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        MainActor.assumeIsolated { add(locations) }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {}
}
