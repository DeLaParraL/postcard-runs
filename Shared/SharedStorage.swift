import Foundation
import RunnerKit

/// A small file both the app and its widget can open, inside their App Group.
enum SharedStorage {
    static let widgetKind = "TodayWidget"

    private static var url: URL? {
        // The App Group's name comes from the build settings, so it changes along with the bundle ID.
        guard let group = Bundle.main.object(forInfoDictionaryKey: "AppGroup") as? String else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appendingPathComponent("today.json")
    }

    static func write(_ snapshot: TodaySnapshot) {
        guard let url, let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: url, options: .atomic)
    }

    static func read() -> TodaySnapshot? {
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(TodaySnapshot.self, from: data)
    }
}
