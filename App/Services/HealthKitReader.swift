import CoreLocation
import Foundation
import HealthKit
import RunnerKit

/// Reads Apple Health and reduces it to plain daily values. Nothing is sent anywhere.
/// The one thing kept on this iPhone is the longest stretch in each past run, so it is worked out once.
final class HealthKitReader: HealthReading, @unchecked Sendable {
    // HKHealthStore is safe to use from any thread, which is what makes "unchecked" true here.
    private let store = HKHealthStore()

    private let heartRate = HKQuantityType(.heartRate)
    private let resting = HKQuantityType(.restingHeartRate)
    private let variability = HKQuantityType(.heartRateVariabilitySDNN)
    private let vo2 = HKQuantityType(.vo2Max)
    private let exercise = HKQuantityType(.appleExerciseTime)
    private let distance = HKQuantityType(.distanceWalkingRunning)
    private let steps = HKQuantityType(.stepCount)
    private let stretches = StretchCache()
    private let sleep = HKCategoryType(.sleepAnalysis)

    private var readTypes: Set<HKObjectType> {
        [heartRate, resting, variability, vo2, exercise, distance, steps, sleep, HKObjectType.workoutType()]
    }

    /// Apple never tells an app whether reading was refused. Refused data just looks empty.
    func requestAccess() async throws {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        try await store.requestAuthorization(toShare: [], read: readTypes)
    }

    func history(through date: Date) async throws -> HealthHistory {
        guard HKHealthStore.isHealthDataAvailable() else { return HealthHistory() }
        let calendar = Calendar.current
        let start = calendar.date(byAdding: .day, value: -45, to: calendar.startOfDay(for: date)) ?? date
        let longAgo = calendar.date(byAdding: .year, value: -1, to: date) ?? start
        let bpm = HKUnit.count().unitDivided(by: .minute())

        async let restingValues = daily(resting, unit: bpm, options: .discreteAverage, from: start, to: date)
        async let hrvValues = daily(variability, unit: .secondUnit(with: .milli), options: .discreteAverage, from: start, to: date)
        async let activeValues = daily(exercise, unit: .minute(), options: .cumulativeSum, from: start, to: date)
        async let sleepValues = sleepHours(from: start, to: date)
        async let vo2Values = fitnessReadings(from: longAgo, to: date)
        async let workoutValues = workouts(from: longAgo, to: date)

        return HealthHistory(
            restingHeartRate: try await restingValues, heartRateVariability: try await hrvValues,
            sleepHours: try await sleepValues, activeMinutes: try await activeValues,
            vo2Max: try await vo2Values, workouts: try await workoutValues
        )
    }

    /// Calls `onChange` when a new workout arrives while the app is open.
    func watchForWorkouts(_ onChange: @escaping @Sendable () -> Void) {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let query = HKObserverQuery(sampleType: .workoutType(), predicate: nil) { _, finished, error in
            if error == nil { onChange() }
            finished()
        }
        store.execute(query)
    }

    private func daily(_ type: HKQuantityType, unit: HKUnit, options: HKStatisticsOptions, from start: Date, to end: Date) async throws -> [Day: Double] {
        let query = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: type, predicate: HKQuery.predicateForSamples(withStart: start, end: end)),
            options: options, anchorDate: Calendar.current.startOfDay(for: start), intervalComponents: DateComponents(day: 1)
        )
        let collection = try await query.result(for: store)
        var values: [Day: Double] = [:]
        collection.enumerateStatistics(from: start, to: end) { statistics, _ in
            let quantity = options.contains(.cumulativeSum) ? statistics.sumQuantity() : statistics.averageQuantity()
            if let quantity { values[Day(statistics.startDate)] = quantity.doubleValue(for: unit) }
        }
        return values
    }

    private func sleepHours(from start: Date, to end: Date) async throws -> [Day: Double] {
        let asleep = HKCategoryValueSleepAnalysis.predicateForSamples(equalTo: HKCategoryValueSleepAnalysis.allAsleepValues)
        let dates = HKQuery.predicateForSamples(withStart: start, end: end)
        let query = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: sleep, predicate: NSCompoundPredicate(andPredicateWithSubpredicates: [asleep, dates]))],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        // Two devices can record the same night, so join overlaps before adding up.
        var nights: [Day: [DateInterval]] = [:]
        for sample in try await query.result(for: store) {
            // Sleep that starts after 6 PM belongs to the next morning.
            let morning = Day(sample.startDate.addingTimeInterval(6 * 3600))
            let interval = DateInterval(start: sample.startDate, end: sample.endDate)
            var night = nights[morning] ?? []
            if let last = night.last, last.end >= interval.start {
                night[night.count - 1] = DateInterval(start: last.start, end: max(last.end, interval.end))
            } else {
                night.append(interval)
            }
            nights[morning] = night
        }
        return nights.mapValues { $0.reduce(0) { $0 + $1.duration } / 3600 }
    }

    private func fitnessReadings(from start: Date, to end: Date) async throws -> [Reading] {
        let query = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: vo2, predicate: HKQuery.predicateForSamples(withStart: start, end: end))],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        let unit = HKUnit(from: "ml/kg*min")
        return try await query.result(for: store).map { Reading(day: Day($0.startDate), value: $0.quantity.doubleValue(for: unit)) }
    }

    private func workouts(from start: Date, to end: Date) async throws -> [WorkoutRecord] {
        let query = HKSampleQueryDescriptor(
            predicates: [.workout(HKQuery.predicateForSamples(withStart: start, end: end))],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        let found = try await query.result(for: store)
        let stretch = await longestStretches(in: found.filter { $0.workoutActivityType == .running })
        let bpm = HKUnit.count().unitDivided(by: .minute())
        return found.map { workout in
            let kind: WorkoutRecord.Kind = switch workout.workoutActivityType {
            case .running: .run
            case .walking, .hiking: .walk
            case .traditionalStrengthTraining, .functionalStrengthTraining, .coreTraining: .strength
            default: .other
            }
            let meters = workout.statistics(for: distance)?.sumQuantity()?.doubleValue(for: .meter())
            return WorkoutRecord(id: workout.uuid, day: Day(workout.startDate), kind: kind, minutes: workout.duration / 60,
                                 kilometers: meters.map { $0 / 1000 }, stretch: stretch[workout.uuid],
                                 averageHeartRate: workout.statistics(for: heartRate)?.averageQuantity()?.doubleValue(for: bpm),
                                 isIndoor: workout.metadata?[HKMetadataKeyIndoorWorkout] as? Bool ?? false)
        }
    }

    /// Looks inside each run, a few at a time. A run that can't be read is left out, not guessed.
    private func longestStretches(in runs: [HKWorkout]) async -> [UUID: RunStretch] {
        var known = await stretches.load()
        let missing = runs.filter { known[$0.uuid] == nil }
        guard !missing.isEmpty else { return known }
        var settled: [UUID: RunStretch] = [:]
        // The Watch can take a while to send every reading, so only runs over a day old are kept.
        let old = Set(missing.filter { $0.endDate < Date.now.addingTimeInterval(-86_400) }.map(\.uuid))
        await withTaskGroup(of: (UUID, RunStretch?).self) { group in
            var waiting = missing.makeIterator()
            func addNext() {
                guard let run = waiting.next() else { return }
                let (id, start, end) = (run.uuid, run.startDate, run.endDate)
                group.addTask {
                    async let steps = self.perMinute(self.steps, unit: .count(), from: start, to: end)
                    async let meters = self.perMinute(self.distance, unit: .meter(), from: start, to: end)
                    guard let steps = try? await steps, let meters = try? await meters else { return (id, nil) }
                    return (id, RunAnalyzer.longestStretch(steps: steps, meters: meters))
                }
            }
            for _ in 0..<6 { addNext() }
            for await (id, stretch) in group {
                if let stretch {
                    known[id] = stretch
                    if old.contains(id) { settled[id] = stretch }
                }
                addNext()
            }
        }
        await stretches.add(settled)
        return known
    }

    /// Heart rate through one run. It is read when a recap opens and nothing is kept.
    func detail(of run: WorkoutRecord) async throws -> RunDetail {
        let find = HKSampleQueryDescriptor(predicates: [.workout(HKQuery.predicateForObject(with: run.id))], sortDescriptors: [], limit: 1)
        guard let workout = try await find.result(for: store).first else { return RunDetail() }
        let (start, end) = (workout.startDate, workout.endDate)
        let count = Int((end.timeIntervalSince(start) / 60).rounded(.up))
        guard (1...360).contains(count) else { return RunDetail() }
        let bpm = HKUnit.count().unitDivided(by: .minute())
        let query = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: heartRate, predicate: HKQuery.predicateForSamples(withStart: start, end: end)),
            options: .discreteAverage, anchorDate: start, intervalComponents: DateComponents(minute: 1)
        )
        let collection = try await query.result(for: store)
        let beats = (0..<count).compactMap { minute in
            collection.statistics(for: start.addingTimeInterval(Double(minute) * 60 + 1))?.averageQuantity()
                .map { RunDetail.Beat(minute: minute, rate: $0.doubleValue(for: bpm)) }
        }
        let whole = workout.statistics(for: heartRate)
        var detail = RunDetail(heartRate: beats, averageHeartRate: whole?.averageQuantity()?.doubleValue(for: bpm),
                         highestHeartRate: whole?.maximumQuantity()?.doubleValue(for: bpm))
        let saved = workout.metadata ?? [:]
        detail.middle = start.addingTimeInterval(end.timeIntervalSince(start) / 2)
        if let warmth = saved[HKMetadataKeyWeatherTemperature] as? HKQuantity, let humidity = saved[HKMetadataKeyWeatherHumidity] as? HKQuantity {
            detail.conditions = Conditions(celsius: warmth.doubleValue(for: .degreeCelsius()), savedHumidity: humidity.doubleValue(for: .percent()))
        }
        return detail
    }

    /// Asked for on its own, when the runner turns on route postcards.
    func requestRouteAccess() async throws {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        try await store.requestAuthorization(toShare: [], read: [HKObjectType.workoutType(), HKSeriesType.workoutRoute()])
    }

    /// Where one run went. The caller turns it into a drawing right away, and nothing is kept.
    func route(of run: WorkoutRecord) async throws -> [RoutePoint] {
        let find = HKSampleQueryDescriptor(predicates: [.workout(HKQuery.predicateForObject(with: run.id))], sortDescriptors: [], limit: 1)
        guard let workout = try await find.result(for: store).first else { return [] }
        let routes = HKSampleQueryDescriptor(predicates: [.workoutRoute(HKQuery.predicateForObjects(from: workout))], sortDescriptors: [SortDescriptor(\.startDate)])
        var places: [CLLocation] = []
        for route in try await routes.result(for: store) {
            for try await place in HKWorkoutRouteQueryDescriptor(route).results(for: store) where (0...50).contains(place.horizontalAccuracy) {
                places.append(place)
            }
        }
        return places.sorted { $0.timestamp < $1.timestamp }.map { RoutePoint(latitude: $0.coordinate.latitude, longitude: $0.coordinate.longitude) }
    }

    /// One total for each minute since the run began. Health removes steps that both
    /// the iPhone and the Watch counted, which adding up raw samples would not.
    private func perMinute(_ type: HKQuantityType, unit: HKUnit, from start: Date, to end: Date) async throws -> [Double] {
        let count = Int((end.timeIntervalSince(start) / 60).rounded(.up))
        // Longer than six hours is a forgotten Stop button.
        guard (1...360).contains(count) else { return [] }
        let query = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: type, predicate: HKQuery.predicateForSamples(withStart: start, end: end)),
            options: .cumulativeSum, anchorDate: start, intervalComponents: DateComponents(minute: 1)
        )
        let collection = try await query.result(for: store)
        return (0..<count).map { minute in
            collection.statistics(for: start.addingTimeInterval(Double(minute) * 60 + 1))?.sumQuantity()?.doubleValue(for: unit) ?? 0
        }
    }
}

/// Remembers the longest stretch in each past run, in a file on this iPhone only.
private actor StretchCache {
    private let url = URL.applicationSupportDirectory.appendingPathComponent("run-stretches.json")
    private var values: [UUID: RunStretch]?

    func load() -> [UUID: RunStretch] {
        if let values { return values }
        let saved = (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode([UUID: RunStretch].self, from: $0) } ?? [:]
        values = saved
        return saved
    }

    func add(_ new: [UUID: RunStretch]) {
        guard !new.isEmpty else { return }
        let all = load().merging(new) { $1 }
        values = all
        guard let data = try? JSONEncoder().encode(all) else { return }
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        var resource = URLResourceValues(), file = url
        resource.isExcludedFromBackup = true
        try? file.setResourceValues(resource)
    }
}
