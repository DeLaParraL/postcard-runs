import Foundation
import RunnerKit
import SwiftData

/// Saves goals, stamps, postcards and lessons read.
@MainActor final class ProfileStore: ProfileStoring {
    private let context: ModelContext
    private var lastSaved: RunnerProfile?

    init(container: ModelContainer) { context = ModelContext(container) }

    static func makeContainer() throws -> ModelContainer {
        let schema = Schema([SavedSettings.self, SavedStamp.self, SavedPostcard.self, SavedLesson.self])
        // Syncing needs a paid Apple Developer membership, so it stays off until the
        // build setting ICLOUD_SYNC is YES. The README explains how to turn it on.
        let sync = (Bundle.main.object(forInfoDictionaryKey: "ICloudSync") as? String) == "YES"
        let configuration = ModelConfiguration(schema: schema, cloudKitDatabase: sync ? .automatic : .none)
        return try ModelContainer(for: schema, configurations: configuration)
    }

    func load() -> RunnerProfile {
        var profile = RunnerProfile()
        // With two devices there can be two settings records. The newest one wins.
        let settings = fetch(SavedSettings.self).max { $0.changed < $1.changed }
        if let settings {
            profile.goal = Goal(rawValue: settings.goal)
            profile.goalSince = settings.goalSince.map(Day.init(number:))
            profile.stage = Stage(rawValue: settings.stage) ?? .runWalk
            profile.planPosition = settings.planPosition
            profile.stageStarted = settings.stageStarted.map(Day.init(number:))
            profile.racePlan = Goal(rawValue: settings.racePlan)
            profile.raceWeek = settings.raceWeek
            profile.raceWeekStarted = settings.raceWeekStarted.map(Day.init(number:))
            if let day = settings.raceDay, let distance = Goal(rawValue: settings.raceDistance) {
                profile.race = Race(name: settings.raceName, distance: distance, day: Day(number: day), packed: Set(settings.racePacked.split(separator: ",").map(String.init)))
            }
            profile.fitnessWeek = settings.fitnessWeek
            profile.lastHardRun = settings.lastHardRun.map(Day.init(number:))
            profile.detail = RunnerProfile.Detail(rawValue: settings.detail) ?? .automatic
            profile.hasSeenNumbersNote = settings.hasSeenNumbersNote
        }
        // One stamp a day, even if two devices each saved one.
        var days = Set<Int>()
        let saved = fetch(SavedStamp.self), gold = Set(saved.filter(\.isGold).map(\.day))
        profile.stamps = saved.sorted { ($0.day, $0.source) < ($1.day, $1.source) }
            .filter { days.insert($0.day).inserted }
            .map { Stamp(day: Day(number: $0.day), source: Stamp.Source(rawValue: $0.source) ?? .run, isGold: gold.contains($0.day)) }
        var cards = Set<String>()
        profile.postcards = fetch(SavedPostcard.self).sorted { $0.day < $1.day }
            .filter { cards.insert($0.cardID).inserted }
            .map { EarnedPostcard(id: $0.cardID, day: Day(number: $0.day), title: $0.title.isEmpty ? nil : $0.title) }
        let lessons = Dictionary(grouping: fetch(SavedLesson.self), by: \.lessonID).compactMapValues { $0.map(\.read).max() }
        profile.lessonsRead = lessons.sorted { $0.value < $1.value }.map(\.key)
        lastSaved = profile
        return profile
    }

    func save(_ profile: RunnerProfile) {
        let old = lastSaved ?? load()
        guard profile != old else { return }

        let settings = fetch(SavedSettings.self).max { $0.changed < $1.changed } ?? {
            let new = SavedSettings()
            context.insert(new)
            return new
        }()
        settings.goal = profile.goal?.rawValue ?? ""
        settings.goalSince = profile.goalSince?.number
        settings.stage = profile.stage.rawValue
        settings.planPosition = profile.planPosition
        settings.stageStarted = profile.stageStarted?.number
        settings.racePlan = profile.racePlan?.rawValue ?? ""
        settings.raceWeek = profile.raceWeek
        settings.raceWeekStarted = profile.raceWeekStarted?.number
        settings.raceName = profile.race?.name ?? ""
        settings.raceDistance = profile.race?.distance.rawValue ?? ""
        settings.raceDay = profile.race?.day.number
        settings.racePacked = profile.race?.packed.sorted().joined(separator: ",") ?? ""
        settings.fitnessWeek = profile.fitnessWeek
        settings.lastHardRun = profile.lastHardRun?.number
        settings.detail = profile.detail.rawValue
        settings.hasSeenNumbersNote = profile.hasSeenNumbersNote
        settings.changed = Date()

        for stamp in profile.stamps where !old.stamps.contains(stamp) {
            // A stamp that turned gold is already saved, so update it instead of adding a second one.
            let same = fetch(SavedStamp.self).filter { $0.day == stamp.day.number }
            if same.isEmpty {
                context.insert(SavedStamp(day: stamp.day.number, source: stamp.source.rawValue, isGold: stamp.isGold))
            } else {
                for old in same { old.isGold = stamp.isGold }
            }
        }
        for card in profile.postcards where !old.postcards.contains(card) {
            context.insert(SavedPostcard(cardID: card.id, day: card.day.number, title: card.title ?? ""))
        }
        if profile.lessonsRead != old.lessonsRead, let newest = profile.lessonsRead.last {
            context.insert(SavedLesson(lessonID: newest, read: Date()))
        }
        // If saving fails, lastSaved stays as it was, so the next save tries again.
        do { try context.save() } catch { return }
        lastSaved = profile
    }

    private func fetch<Model: PersistentModel>(_ type: Model.Type) -> [Model] {
        (try? context.fetch(FetchDescriptor<Model>())) ?? []
    }
}
