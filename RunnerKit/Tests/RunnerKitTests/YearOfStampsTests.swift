import Foundation
import Testing
@testable import RunnerKit

private func day(_ year: Int, _ month: Int, _ number: Int) -> Day {
    Day(Day.utc.date(from: DateComponents(year: year, month: month, day: number, hour: 12))!, calendar: Day.utc)
}

@Suite struct YearOfStamps {
    @Test func everyDayHasItsOwnPicture() {
        let table = DayPictures.table
        #expect(table.map(\.count) == [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31])
        let all = table.flatMap { $0 }
        #expect(Set(all.map(\.art)).count == 366 && Set(all.map(\.name)).count == 366)
        #expect(all.allSatisfy { !$0.name.isEmpty && (0...2).contains($0.colors) && (0...3).contains($0.season) })
        // A whole year, moving holidays included, never shows one picture twice.
        for year in 2027...2036 {
            let first = day(year, 1, 1), days = day(year + 1, 1, 1) - first
            // Eid al-Fitr falls twice in 2033, in January and December.
            #expect(Set((0..<days).map { DayPictures.picture(on: first.adding($0)).art }).count == (year == 2033 ? days - 1 : days), "\(year)")
        }
    }

    @Test func everyPictureIsInTheApp() {
        let assets = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../Assets").standardized
        // The package can be tested without the app beside it.
        guard FileManager.default.fileExists(atPath: assets.path) else { return }
        func exists(_ catalog: String, _ name: String) -> Bool { FileManager.default.fileExists(atPath: assets.appending(path: "\(catalog).xcassets/\(name).imageset/image.png").path) }
        for picture in DayPictures.table.flatMap({ $0 }) { #expect(exists("Shared", picture.art), "\(picture.art)") }
        for year in 2027...2036 { for offset in 0..<366 {
            let art = DayPictures.picture(on: day(year, 1, 1).adding(offset)).art
            if !exists("Shared", art) { Issue.record("\(art)") }
        } }
        for card in PostcardCatalog.milestones + PostcardCatalog.stampCards { #expect(exists("App", card.art), "\(card.art)") }
    }

    @Test func holidaysLandOnTheirDates() {
        let expected: [(Day, String)] = [
            (day(2027, 1, 1), "New Year's Day"), (day(2027, 1, 18), "Martin Luther King Jr. Day"), (day(2027, 2, 6), "Lunar New Year"),
            (day(2027, 2, 14), "Valentine's Day"), (day(2028, 2, 29), "Leap Day"), (day(2027, 3, 28), "Easter"), (day(2028, 4, 16), "Easter"),
            (day(2027, 5, 9), "Mother's Day"), (day(2027, 5, 31), "Memorial Day"), (day(2027, 6, 2), "Global Running Day"), (day(2027, 6, 20), "Father's Day"),
            (day(2027, 7, 4), "Independence Day"), (day(2027, 9, 6), "Labor Day"), (day(2027, 10, 2), "Rosh Hashanah"), (day(2027, 10, 29), "Diwali"),
            (day(2027, 10, 31), "Halloween"), (day(2027, 11, 25), "Thanksgiving"), (day(2027, 12, 25), "Christmas Day"),
            // In 2027 Hanukkah's first two days are Christmas and Kwanzaa, so its stamp moves to the third.
            (day(2027, 12, 26), "Kwanzaa begins"), (day(2027, 12, 27), "Hanukkah"), (day(2028, 12, 13), "Hanukkah"),
        ]
        for (day, name) in expected {
            let picture = DayPictures.picture(on: day)
            #expect(picture.name == name && picture.isHoliday, "\(day.dateText): \(picture.name)")
        }
        #expect(!DayPictures.picture(on: day(2027, 1, 7)).isHoliday)
    }

    @Test func theMoonIsFullAboutOnceAMonth() {
        let full = (0..<365).map { day(2027, 1, 1).adding($0) }.filter(\.hasFullMoon)
        #expect((12...13).contains(full.count), "\(full.count)")
        // January 22, 2027.
        #expect(abs(full[0] - day(2027, 1, 22)) <= 1, "\(full[0].dateText)")
    }
}

@MainActor @Suite struct SecretPostcards {
    /// The postcards a runner gets by resting on `last`, after these stamps.
    private func found(_ stamps: [Stamp], on last: Day, _ edit: (inout RunnerProfile) -> Void = { _ in }) -> Set<String> {
        var state = RunnerState(profile: RunnerProfile(goal: .firstFiveK))
        state.profile.stamps = stamps
        edit(&state.profile)
        state.log.entries[last] = DayEntry(suggested: .rest)
        return Set(state.rest(today: last).compactMap { if case .postcard(let card) = $0 { card.id } else { nil } })
    }
    private func every(_ step: Int, from first: Day, count: Int, _ source: Stamp.Source = .run) -> [Stamp] {
        (0..<count).map { Stamp(day: first.adding($0 * step), source: source) }
    }

    @Test func thereAreEnoughPostcards() {
        let all = PostcardCatalog.milestones + PostcardCatalog.stampCards
        #expect(PostcardCatalog.count >= 53 && Set(all.map(\.id)).count == all.count && Set(all.map(\.name)).count == all.count && Set(all.map(\.art)).count == all.count)
        #expect(PostcardCatalog.secrets.count == 14 && PostcardCatalog.secrets.allSatisfy(\.isSecret))
    }
    @Test func datesAreFoundOnTheDay() {
        #expect(found([], on: day(2027, 1, 1)).contains("new-year"))
        #expect(found([], on: day(2027, 10, 31)).contains("halloween"))
        #expect(found([], on: day(2028, 2, 29)).contains("leap-day"))
        #expect(found([], on: day(2027, 6, 21)).contains("midsummer"))
        #expect(found([], on: day(2027, 3, 3)).isEmpty)
    }
    @Test func aYearAllowsMissedDays() {
        let first = day(2027, 1, 5)
        // One stamp every 12 days is plenty.
        #expect(found(every(12, from: first, count: 30), on: first.adding(365)).isSuperset(of: ["one-year", "four-seasons", "month-in"]))
        #expect(!found(every(12, from: first, count: 30), on: first.adding(364)).contains("one-year"))
        #expect(!found(every(5, from: first, count: 11, .rest), on: first.adding(400)).contains("one-year"))
    }
    @Test func aMonthCountsRestAsMuchAsRuns() {
        let first = day(2027, 3, 1)
        #expect(found(every(2, from: first, count: 11, .rest), on: first.adding(30)).contains("month-in"))
        #expect(!found(every(2, from: first, count: 11, .rest), on: first.adding(29)).contains("month-in"))
    }
    @Test func stickingWithAGoalAndChangingIt() {
        let first = day(2027, 3, 1), stamps = every(3, from: first, count: 18)
        #expect(found(stamps, on: first.adding(56)) { $0.goalSince = first }.contains("goal-kept"))
        let changed = found(stamps, on: first.adding(56)) { $0.goalSince = first.adding(20) }
        #expect(changed.contains("new-goal") && !changed.contains("goal-kept"))
    }
    @Test func fiveKindsOnOneCard() {
        let first = day(2027, 3, 1), kinds: [Stamp.Source] = [.run, .walk, .strength, .lesson]
        #expect(found(kinds.enumerated().map { Stamp(day: first.adding($0.offset), source: $0.element) }, on: first.adding(4)).contains("full-house"))
        // The same five kinds across two cards don't count.
        let late = [Stamp(day: first.adding(-1), source: .run)] + kinds.enumerated().map { Stamp(day: first.adding($0.offset), source: $0.element) }
        #expect(!found(late, on: first.adding(4)).contains("full-house"))
    }
    @Test func onlySuggestedRunsCount() {
        let first = day(2027, 3, 1)
        #expect(found(every(3, from: first, count: 10), on: first.adding(31)).contains("runs-10"))
        #expect(!found(every(3, from: first, count: 9), on: first.adding(31)).contains("runs-10"))
        #expect(!found(every(3, from: first, count: 30, .walk), on: first.adding(91)).contains("runs-10"))
    }
    @Test func allTheLessonsAndTwentyFiveCards() {
        #expect(found([], on: day(2027, 3, 3)) { $0.lessonsRead = LessonLibrary.all.map(\.id) }.contains("all-lessons"))
        #expect(found([], on: day(2027, 3, 3)) { $0.postcards = (0..<25).map { EarnedPostcard(id: "x\($0)", day: day(2027, 1, 1)) } }.contains("cards-25"))
    }
    @Test func aSecretStaysSecretUntilItIsFound() {
        let services = SampleServices(.freshMorning)
        services.profile.postcards = []
        let page = PostcardsViewModel(app: services.makeApp())
        #expect(page.upcoming.allSatisfy { !$0.isSecret } && page.secretsLeft == 14 && page.progressLine == "0 of \(PostcardCatalog.count) postcards found")
        services.profile.postcards = [EarnedPostcard(id: "halloween", day: day(2027, 10, 31)), EarnedPostcard(id: "sunset-pier-2", day: day(2027, 10, 31))]
        let later = PostcardsViewModel(app: services.makeApp())
        #expect(later.secretsLeft == 13 && later.earned.contains { $0.backLine == "Earned a stamp on Halloween" })
        #expect(later.progressLine.hasPrefix("1 of"))
    }
    @Test func choosingAGoalRemembersTheDay() {
        let app = SampleServices(.freshMorning).makeApp()
        app.choose(.tenK)
        #expect(app.state.profile.goalSince == app.today)
    }
    @Test func anOldSnapshotStillOpens() throws {
        let old = #"{"day":{"number":9500},"title":"a","detail":"b","kind":"run","stamps":3,"isDone":false,"art":["stamp-run-1"]}"#
        let snapshot = try JSONDecoder().decode(TodaySnapshot.self, from: Data(old.utf8))
        #expect(snapshot.newestStamps.count == 3)
    }
}
