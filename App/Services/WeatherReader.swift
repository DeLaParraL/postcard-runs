import CoreLocation
import Foundation
import RunnerKit
import WeatherKit

/// Gets today's forecast from Apple Weather for roughly where the runner is.
/// Neither the place nor the weather is saved.
struct WeatherReader: WeatherReading {
    func today(_ now: Date) async throws -> DayForecast {
        let place = try await roughPlace()
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: now)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? now.addingTimeInterval(86_400)
        do {
            async let hourly = WeatherService.shared.weather(for: place, including: .hourly(startDate: start, endDate: end))
            async let source = WeatherService.shared.attribution
            let hours = try await hourly.forecast.map { hour in
                DayForecast.Hour(start: hour.date, conditions: Conditions(celsius: hour.temperature.converted(to: .celsius).value, humidity: hour.humidity),
                                 isStormy: Self.storms.contains(hour.condition))
            }
            let credit = try await source
            // The app is always dark, so it uses the mark made for dark screens.
            return DayForecast(hours: hours, fetched: now, credit: WeatherCredit(name: credit.serviceName, mark: credit.combinedMarkDarkURL, legalPage: credit.legalPageURL))
        } catch {
            throw WeatherProblem.unavailable
        }
    }

    private static let storms: Set<WeatherCondition> = [.thunderstorms, .isolatedThunderstorms, .scatteredThunderstorms, .strongStorms, .tropicalStorm, .hurricane, .hail]

    /// Asks for location the first time. The Info file asks for approximate location only, which is plenty for weather.
    private func roughPlace() async throws -> CLLocation {
        try await withThrowingTaskGroup(of: CLLocation.self) { group in
            group.addTask {
                let session = CLServiceSession(authorization: .whenInUse)
                defer { session.invalidate() }
                for try await update in CLLocationUpdate.liveUpdates() {
                    if update.authorizationDenied || update.authorizationDeniedGlobally || update.authorizationRestricted { throw WeatherProblem.notAllowed }
                    if let place = update.location?.coordinate {
                        // Two decimals is about a kilometer.
                        return CLLocation(latitude: (place.latitude * 100).rounded() / 100, longitude: (place.longitude * 100).rounded() / 100)
                    }
                }
                throw WeatherProblem.unavailable
            }
            // Long enough to answer Apple's question, short enough not to keep looking all day.
            group.addTask {
                try await Task.sleep(for: .seconds(45))
                throw WeatherProblem.unavailable
            }
            defer { group.cancelAll() }
            guard let place = try await group.next() else { throw WeatherProblem.unavailable }
            return place
        }
    }
}
