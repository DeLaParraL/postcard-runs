import Foundation

/// Small files on the Watch. They can hold heart rate ranges, so they are left out of backups.
enum WatchStore {
    enum Name: String { case today, currentRun }

    private static func url(_ name: Name) -> URL {
        URL.applicationSupportDirectory.appending(path: "\(name.rawValue).json")
    }

    static func write(_ data: Data, to name: Name) {
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        var url = url(name)
        try? data.write(to: url, options: .atomic)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
    }

    static func read(_ name: Name) -> Data? { try? Data(contentsOf: url(name)) }
    static func delete(_ name: Name) { try? FileManager.default.removeItem(at: url(name)) }
}
