import Foundation
import HealthKit
import RunnerKit

/// Reads Apple Health and reduces it to plain daily values. Nothing here is saved or sent anywhere.
final class HealthKitReader: HealthReading, @unchecked Sendable {
    // HKHealthStore is safe to use from any thread, which is what makes "unchecked" true here.
    private let store = HKHealthStore()

    private let resting = HKQuantityType(.restingHeartRate)
    private let variability = HKQuantityType(.heartRateVariabilitySDNN)
    private let vo2 = HKQuantityType(.vo2Max)
    private let exercise = HKQuantityType(.appleExerciseTime)
    private let distance = HKQuantityType(.distanceWalkingRunning)
    private let sleep = HKCategoryType(.sleepAnalysis)

    private var readTypes: Set<HKObjectType> {
        [resting, variability, vo2, exercise, distance, sleep, HKObjectType.workoutType()]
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
        return try await query.result(for: store).map { workout in
            let kind: WorkoutRecord.Kind = switch workout.workoutActivityType {
            case .running: .run
            case .walking, .hiking: .walk
            case .traditionalStrengthTraining, .functionalStrengthTraining, .coreTraining: .strength
            default: .other
            }
            let meters = workout.statistics(for: distance)?.sumQuantity()?.doubleValue(for: .meter())
            return WorkoutRecord(id: workout.uuid, day: Day(workout.startDate), kind: kind,
                                 minutes: workout.duration / 60, kilometers: meters.map { $0 / 1000 })
        }
    }
}
