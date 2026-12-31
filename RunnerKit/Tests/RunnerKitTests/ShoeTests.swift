import Foundation
import Testing
@testable import RunnerKit

@Suite struct ShoeRackTests {
    private func run(_ ago: Int, km: Double? = 5, minutes: Double = 40) -> WorkoutRecord {
        WorkoutRecord(day: today.adding(-ago), kind: .run, minutes: minutes, kilometers: km)
    }
    private func state(_ workouts: [WorkoutRecord], pairs: [Shoe] = []) -> RunnerState {
        var state = RunnerState(profile: RunnerProfile(goal: .firstFiveK), history: HealthHistory(workouts: workouts))
        var rack = ShoeRack()
        for pair in pairs { rack.add(pair, found: state.runsForShoes(), isMain: true) }
        if !pairs.isEmpty { state.log.shoes = rack }
        return state
    }

    @Test func countsRunsSinceTheFirstDayAndNeverTwice() {
        let shoe = Shoe(name: "A", started: today.adding(-10), extraKilometers: 20)
        var s = state([run(20), run(10), run(3)], pairs: [shoe])
        #expect(s.log.shoes!.kilometers(on: shoe.id) == 30)
        for _ in 0..<3 { _ = s.refresh(today: today) }
        #expect(s.log.shoes!.kilometers(on: shoe.id) == 30)
        s.history.workouts.append(run(0, km: 4))
        _ = s.refresh(today: today)
        #expect(s.log.shoes!.kilometers(on: shoe.id) == 34)
    }
    @Test func walksDoNotCountAndAMissingDistanceIsEstimated() {
        let shoe = Shoe(name: "A", started: today.adding(-10))
        let walk = WorkoutRecord(day: today, kind: .walk, minutes: 60, kilometers: 6)
        let s = state([walk, run(1, km: nil, minutes: 40), run(2, km: 0, minutes: 16), run(3, km: nil, minutes: 2)], pairs: [shoe])
        #expect(s.log.shoes!.kilometers(on: shoe.id) == 7)
        #expect(s.log.shoes!.runs(in: shoe.id).allSatisfy { $0.isEstimate })
    }
    @Test func aNewMainPairLeavesOldRunsAlone() {
        let old = Shoe(name: "Old", started: today.adding(-30)), new = Shoe(name: "New", started: today.adding(-30))
        var s = state([run(9), run(4)], pairs: [old])
        s.log.shoes!.add(new, found: s.runsForShoes(), isMain: true)
        s.history.workouts.append(run(0))
        _ = s.refresh(today: today)
        #expect(s.log.shoes!.kilometers(on: old.id) == 10 && s.log.shoes!.kilometers(on: new.id) == 5)
        let moved = s.log.shoes!.runs(in: old.id)[0].id
        s.log.shoes!.move(run: moved, to: new.id)
        _ = s.refresh(today: today)
        #expect(s.log.shoes!.kilometers(on: old.id) == 5 && s.log.shoes!.kilometers(on: new.id) == 10)
    }
    @Test func aRunInAnotherPairStaysOutUntilThatPairIsAdded() {
        let shoe = Shoe(name: "A", started: today.adding(-5))
        var s = state([run(1)], pairs: [shoe])
        s.log.shoes!.move(run: s.log.shoes!.runs[0].id, to: nil)
        _ = s.refresh(today: today)
        #expect(s.log.shoes!.kilometers(on: shoe.id) == 0)
        let second = Shoe(name: "B", started: today.adding(-3))
        s.log.shoes!.add(second, found: s.runsForShoes(), isMain: false)
        #expect(s.log.shoes!.kilometers(on: second.id) == 5 && s.log.shoes!.runs.count == 1)
        #expect(s.log.shoes!.main == shoe.id)
    }
    @Test func aRunReportedByHandStepsAsideForTheWatch() {
        let shoe = Shoe(name: "A", started: today.adding(-5)), other = Shoe(name: "B", started: today)
        var s = state([], pairs: [shoe])
        s.log.results = [result(daysAgo: 0, RunPlanner.easy(32))]
        _ = s.refresh(today: today)
        let counted = s.log.shoes!.runs
        #expect(counted.count == 1 && counted[0].isEstimate && !counted[0].isFromHealth)
        s.log.shoes!.add(other, found: s.runsForShoes(), isMain: false)
        s.log.shoes!.move(run: counted[0].id, to: other.id)
        s.history.workouts = [run(0, km: 4.4)]
        _ = s.refresh(today: today)
        #expect(s.log.shoes!.runs.count == 1 && s.log.shoes!.kilometers(on: other.id) == 4.4)
        // Health goes quiet again, and nothing is counted a second time.
        s.history.workouts = []
        _ = s.refresh(today: today)
        #expect(s.log.shoes!.runs.count == 1)
    }
    @Test func correctingTheTotalKeepsAddingRuns() {
        let shoe = Shoe(name: "A", started: today.adding(-5))
        var s = state([run(1), run(2)], pairs: [shoe])
        s.log.shoes!.setKilometers(4, on: shoe.id)
        #expect(s.log.shoes!.kilometers(on: shoe.id) == 4)
        s.history.workouts.append(run(0))
        _ = s.refresh(today: today)
        #expect(s.log.shoes!.kilometers(on: shoe.id) == 9)
    }
    @Test func retiringAndDeletingPassTheMainPairOn() {
        let a = Shoe(name: "A", started: today.adding(-9)), b = Shoe(name: "B", started: today.adding(-5))
        var s = state([run(1)], pairs: [a, b])
        #expect(s.log.shoes!.main == b.id)
        s.log.shoes!.retire(b.id, on: today)
        #expect(s.log.shoes!.main == a.id && s.log.shoes!.retired.map(\.id) == [b.id])
        s.log.shoes!.delete(a.id)
        #expect(s.log.shoes!.main == nil)
        s.log.shoes!.bringBack(b.id)
        #expect(s.log.shoes!.main == b.id)
        // A deleted pair's run doesn't jump to the pair that is left.
        let before = s.log.shoes!.kilometers(on: b.id)
        _ = s.refresh(today: today)
        #expect(s.log.shoes!.kilometers(on: b.id) == before)
    }
    @Test func aLogSavedBeforeShoesStillOpens() throws {
        var old = try JSONSerialization.jsonObject(with: JSONEncoder().encode(TrainingLog())) as! [String: Any]
        old["shoes"] = nil
        let log = try JSONDecoder().decode(TrainingLog.self, from: JSONSerialization.data(withJSONObject: old))
        #expect(log.shoes == nil)
        let s = state([run(1)], pairs: [Shoe(name: "A", started: today.adding(-5))])
        let saved = try JSONDecoder().decode(TrainingLog.self, from: JSONEncoder().encode(s.log))
        #expect(saved == s.log)
    }
}

@Suite struct ShoeWearTests {
    @Test func itAsksForALookAndThenStaysQuiet() {
        #expect(ShoeWear(kilometers: 499, checkedAt: nil).stage == .settled && !ShoeWear(kilometers: 499, checkedAt: nil).isDue)
        #expect(ShoeWear(kilometers: 500, checkedAt: nil).stage == .lookDue)
        #expect(ShoeWear(kilometers: 599, checkedAt: 500).stage == .looksFine)
        #expect(ShoeWear(kilometers: 600, checkedAt: 500).stage == .lookDue)
        let late = ShoeWear(kilometers: 820, checkedAt: 790)
        #expect(late.stage == .pastRange && !late.isDue && ShoeWear(kilometers: 820, checkedAt: nil).isDue)
    }
}

@MainActor @Suite struct ShoesPageTests {
    private func open(_ sample: SampleData = .weekNine) async -> (AppModel, ShoesViewModel) {
        let app = SampleServices(sample).makeApp()
        await app.refresh()
        return (app, ShoesViewModel(app: app))
    }

    @Test func aWornPairShowsUpOnTodayUntilItIsChecked() async throws {
        let (app, page) = await open()
        let reminder = try #require(page.reminder)
        #expect(reminder.text.hasPrefix("Coral everyday pair reached 5"))
        #expect(page.pair(reminder.id)?.status == "Worth a look")
        page.stillGood(reminder.id)
        #expect(page.reminder == nil && page.pair(reminder.id)?.status == "You checked them")
        #expect(app.state.log.shoes?.pair(reminder.id)?.checkedAt != nil)
    }
    @Test func healthConcernsComeFirst() async {
        let (app, page) = await open()
        #expect(page.reminder != nil)
        await app.answer(.emergency)
        #expect(page.reminder == nil)
    }
    @Test func addingAPairPreviewsAndSaves() async {
        let services = SampleServices(.freshMorning)
        let app = services.makeApp()
        await app.refresh()
        let page = ShoesViewModel(app: app)
        #expect(!page.hasPairs && page.reminder == nil && page.run(on: app.today) == nil)
        #expect(page.preview(since: app.today) == nil)
        #expect(page.preview(since: app.today.adding(-30))?.hasPrefix("8 runs since then add ") == true)
        page.add(name: "   ", started: app.today)
        #expect(!page.hasPairs)
        page.add(name: " Blue ", started: app.today.adding(-30), extraKilometers: 10)
        #expect(page.pairs.map(\.name) == ["Blue"] && page.pairs[0].isMain && page.pairs[0].kilometers > 10)
        #expect(page.pairs[0].detail.contains("at this rate"), "\(page.pairs[0].detail)")
        #expect(services.log.shoes?.pairs.count == 1)
    }
    @Test func theRecapKnowsTheShoesAndCanChangeThem() async throws {
        let services = SampleServices(.weekNine)
        let app = services.makeApp()
        await app.refresh()
        services.recordRun(minutes: 30)
        await app.refresh()
        let page = ShoesViewModel(app: app)
        let run = try #require(page.run(on: app.today))
        #expect(run.shoeName == "Coral everyday pair")
        let teal = try #require(page.pairs.first { $0.name == "Teal pair" })
        page.move(run: run.id, to: teal.id)
        #expect(page.run(on: app.today)?.shoeName == "Teal pair" && page.pair(teal.id)?.distance == "3.5 km")
        #expect(page.recentRuns(in: teal.id).count == 1)
    }
}
