import Foundation
import Testing
@testable import RunnerKit

@Suite struct YearInPostcardsTests {
    private func day(_ year: Int, _ month: Int, _ day: Int) -> Day { Day(Day.utc.date(from: DateComponents(year: year, month: month, day: day))!, calendar: Day.utc) }
    private func state() -> RunnerState {
        var state = RunnerState()
        state.profile.stamps = [Stamp(day: day(2026, 12, 30), source: .run), Stamp(day: day(2027, 3, 1), source: .run), Stamp(day: day(2027, 3, 2), source: .rest, isGold: true),
                                Stamp(day: day(2027, 6, 5), source: .lesson), Stamp(day: day(2028, 1, 2), source: .run)]
        state.profile.postcards = [EarnedPostcard(id: PostcardCatalog.secrets[0].id, day: day(2027, 3, 1)), EarnedPostcard(id: PostcardCatalog.stampCards[0].id, day: day(2028, 1, 2))]
        state.history.workouts = [WorkoutRecord(day: day(2026, 12, 30), kind: .run, minutes: 60, kilometers: 9), WorkoutRecord(day: day(2027, 3, 1), kind: .run, minutes: 65, kilometers: 8.6)]
        return state
    }

    @Test func itOpensInDecemberAndJanuaryOnly() {
        #expect(YearInPostcards(state: state(), today: day(2027, 12, 1))?.year == 2027)
        #expect(YearInPostcards(state: state(), today: day(2028, 1, 31))?.year == 2027)
        #expect(YearInPostcards(state: state(), today: day(2027, 11, 30)) == nil && YearInPostcards(state: state(), today: day(2028, 2, 1)) == nil)
        #expect(YearInPostcards(state: RunnerState(), today: day(2027, 12, 1)) == nil)
    }

    @Test func itCountsOnlyThatYear() throws {
        let year = try #require(YearInPostcards(state: state(), today: day(2028, 1, 10)))
        #expect(year.stamps.count == 3 && year.postcards.count == 1 && year.brightestMonth == "March")
        #expect(year.numbers == ["8+ km", "1+ hours of running"])
        #expect(YearInPostcards(state: state(), today: day(2027, 12, 31))?.numbers == ["8 km", "1 hour of running"])
        #expect(year.facts.map(\.value) == ["3", "1", "1", "1", "2"])
    }

    @MainActor @Test func sharingKeepsSecretsAndNumbersPrivate() throws {
        let model = YearShareModel(year: try #require(YearInPostcards(state: state(), today: day(2028, 1, 10))))
        #expect(model.tiles == [nil] && model.hasSecrets)
        #expect(!model.spoken.contains("km") && !model.spoken.contains(PostcardCatalog.secrets[0].name))
        model.addsNumbers = true
        #expect(model.spoken.contains("8+ km"))
    }

    @MainActor @Test func aFullYearMakesNineTiles() throws {
        var state = state()
        state.profile.postcards = PostcardCatalog.milestones.map { EarnedPostcard(id: $0.id, day: day(2027, 5, 5)) }
        let year = try #require(YearInPostcards(state: state, today: day(2027, 12, 31)))
        #expect(Set(year.collage.map(\.id)).count == 9)
    }
}
