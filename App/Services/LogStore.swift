import Foundation
import RunnerKit

/// Saves check-ins and run results in a file on this iPhone. It is encrypted until the
/// phone is first unlocked and left out of iCloud backups, because it holds health answers.
@MainActor final class LogStore: LogStoring {
    private let url: URL

    init() {
        let folder = URL.applicationSupportDirectory
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        url = folder.appendingPathComponent("training-log.json")
    }

    func load() -> TrainingLog {
        guard let data = try? Data(contentsOf: url) else { return TrainingLog() }
        do {
            return try JSONDecoder().decode(TrainingLog.self, from: data)
        } catch {
            // Keep a file this version can't read, rather than saving over it.
            try? FileManager.default.moveItem(at: url, to: url.appendingPathExtension("unreadable"))
            return TrainingLog()
        }
    }

    func save(_ log: TrainingLog) {
        guard let data = try? JSONEncoder().encode(log) else { return }
        try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var file = url
        try? file.setResourceValues(values)
    }
}
