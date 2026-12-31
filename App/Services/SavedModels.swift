import Foundation
import RunnerKit
import SwiftData

// SwiftData saves these, and iCloud can sync them. iCloud adds three rules:
// every property needs a default, nothing may be marked unique, and two devices
// can create the same thing. ProfileStore removes those duplicates when it loads.
//
// Health readings, symptoms and fitness scores must never be added to these models.

@Model final class SavedSettings {
    var goal: String = ""
    var goalSince: Int?
    var stage: Int = 0
    var planPosition: Int = 0
    var stageStarted: Int?
    var racePlan: String = ""
    var raceWeek: Int = 0
    var raceWeekStarted: Int?
    var raceName: String = ""
    var raceDistance: String = ""
    var raceDay: Int?
    var racePacked: String = ""
    var fitnessWeek: Int = 0
    var lastHardRun: Int?
    var detail: String = "automatic"
    var hasSeenNumbersNote: Bool = false
    var changed: Date = Date.distantPast
    init() {}
}

@Model final class SavedStamp {
    var day: Int = 0
    var source: String = "run"
    var isGold: Bool = false
    init(day: Int, source: String, isGold: Bool) {
        self.day = day
        self.source = source
        self.isGold = isGold
    }
}

@Model final class SavedPostcard {
    var cardID: String = ""
    var day: Int = 0
    /// The race's name, or empty.
    var title: String = ""
    init(cardID: String, day: Int, title: String) {
        self.cardID = cardID
        self.title = title
        self.day = day
    }
}

@Model final class SavedLesson {
    var lessonID: String = ""
    var read: Date = Date.distantPast
    init(lessonID: String, read: Date) {
        self.lessonID = lessonID
        self.read = read
    }
}
