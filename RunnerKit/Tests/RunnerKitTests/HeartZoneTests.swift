import Foundation
import Testing
@testable import RunnerKit

@Suite struct Zones {
    let today = Day(Date())

    @Test func theyMatchTheWorkedExample() throws {
        let zones = try #require(HeartZones(age: 40, resting: 64))
        #expect(zones.edges == [134, 145, 157, 168])
        #expect(zones.range(1...2) == "under 145 bpm" && zones.range(4...4) == "157 to 167 bpm" && zones.range(5...5) == "168 bpm and up")
        #expect([133, 134, 144.4, 145, 156, 157, 168, 200].map(zones.zone) == [1, 2, 2, 3, 3, 4, 5, 5])
    }

    /// Every adult age with every believable resting heart rate.
    @Test func theyMakeSenseForEveryone() {
        var made = 0
        for age in 18...100 {
            for resting in 35...100 {
                guard let zones = HeartZones(age: age, resting: Double(resting)) else { continue }
                made += 1
                #expect(zones.edges == zones.edges.sorted() && Set(zones.edges).count == 4, "\(age), \(resting)")
                #expect(zones.edges[0] > resting && Double(zones.edges[3]) < zones.highest, "\(age), \(resting)")
            }
        }
        #expect(made > 5000)
    }

    @Test func theyDifferForPeopleTheSameAge() throws {
        let calm = try #require(HeartZones(age: 35, resting: 50)), quick = try #require(HeartZones(age: 35, resting: 75))
        #expect(calm.zone(of: 145) > quick.zone(of: 145))
    }

    @Test func impossibleNumbersGiveNoZones() {
        #expect(HeartZones(age: 12, resting: 60) == nil && HeartZones(age: 40, resting: 0) == nil && HeartZones(age: 100, resting: 105) == nil)
    }

    @Test func oneOddMorningChangesNothing() {
        var readings = Dictionary(uniqueKeysWithValues: (0..<10).map { (today.adding(-$0), 60.0) })
        readings[today] = 95
        #expect(HeartZones.usualResting(readings, today: today) == 60)
        #expect(HeartZones.usualResting(readings.filter { today - $0.key < 6 }, today: today) == nil)
        #expect(HeartZones.usualResting(readings, today: today.adding(60)) == nil, "old readings don't count")
    }

    @Test func hardSessionsShowAZoneOnlyWhenRepeatsAreLong() {
        for week in VO2MaxPlan.weeks {
            let feel = RunFeel(week.session(week: 0))
            #expect(feel.zones == (week.hard >= 3 ? 4...4 : nil) && feel.easyLimit == nil && !feel.talk.contains("sentences"))
        }
        let easy = RunFeel(RunPlanner.easy(30))
        #expect(easy.zones == 1...2 && easy.easyLimit == 2)
    }
}

@MainActor @Suite struct ZonesOnScreen {
    private func app(_ sample: SampleData = .freshMorning, change: (SampleServices) -> Void = { _ in }) async -> AppModel {
        let services = SampleServices(sample)
        change(services)
        let app = services.makeApp()
        await app.refresh()
        return app
    }
    private func page(_ app: AppModel) -> HeartZonesViewModel { HeartZonesViewModel(app: app, run: TodayViewModel(app: app).run) }

    @Test func itAsksBeforeShowingNumbers() async {
        let app = await app { $0.log.goesByFeel = nil }
        #expect(page(app).status == .ask && page(app).range == nil && page(app).rows.allSatisfy { $0.range == nil })
        page(app).goByFeel(false)
        #expect(page(app).range?.hasPrefix("Zones 1 to 2, under") == true && page(app).rows.filter(\.isForThisRun).map(\.id) == [1, 2])
        page(app).goByFeel(true)
        #expect(page(app).status == .byFeel && page(app).todayLine == "Easy enough to talk.")
    }

    @Test func aHardSessionSaysWhenTheZoneCounts() async {
        let app = await app(.vo2Plan)
        #expect(page(app).range == "Zone 4, 160 to 171 bpm, by the last minute of a strong part", "\(page(app).range ?? "none")")
    }

    @Test func aHealthConditionMeansGoingByFeel() async {
        let app = await app { $0.log.goesByFeel = nil }
        app.finishScreening(needsDoctor: true)
        #expect(page(app).status == .byFeel)
        app.finishScreening(needsDoctor: false)
        #expect(page(app).status == .byFeel, "a later answer doesn't bring the numbers back by itself")
    }

    @Test func missingInformationLeavesTheFeeling() async {
        for (change, status) in [({ $0.log.about = nil }, .needsBirthYear), ({ $0.log.usesHealth = false }, .needsHealth),
                                 ({ $0.health.restingHeartRate = [:] }, .needsReadings)] as [((SampleServices) -> Void, HeartZonesViewModel.Status)] {
            let page = HeartZonesViewModel(app: await app(change: change), run: RunPlanner.easy(20))
            #expect(page.status == status && page.zones == nil && page.explanation != nil && page.feel != nil)
        }
    }

    @Test func zonesStayOutOfWhatSyncs() throws {
        let words = String(decoding: try JSONEncoder().encode(SampleData.vo2Plan.state(today: Day(Date())).profile), as: UTF8.self).lowercased()
        #expect(!words.contains("zone") && !words.contains("feel") && !words.contains("heart"))
    }

    private func recap(_ sample: SampleData = .freshMorning, rate: Double, change: (SampleServices) -> Void = { _ in }) async -> RecapViewModel {
        let services = SampleServices(sample)
        change(services)
        services.heartRate = rate
        let app = services.makeApp()
        await app.refresh()
        services.recordRun(minutes: 30)
        await app.refresh()
        app.finishRun(finishedEveryPart: true, feeling: .good)
        let recap = RecapViewModel(day: app.today, app: app)
        await recap.load()
        return recap
    }

    @Test func theRecapCountsMinutesAndStaysKind() async {
        // The sample runner is 34 with a resting heart rate of 64: zone 2 starts at 136, zone 3 at 148.
        let easy = await recap(rate: 140), high = await recap(rate: 160), over = await recap(rate: 190)
        #expect(easy.zoneTimes.map(\.minutes) == [0, 30, 0, 0, 0] && easy.zoneNote?.hasPrefix("Most of this run") == true, "\(easy.zoneTimes)")
        #expect(high.zoneTimes.reduce(0) { $0 + $1.minutes } == 30 && high.zoneNote?.contains("If you could still chat, you did it right") == true)
        #expect(over.zoneNote?.contains("probably a bit higher") == true)
        for note in [easy, high, over].compactMap(\.zoneNote) { #expect(!["fail", "too fast", "wrong"].contains { note.lowercased().contains($0) }) }
        let byFeel = await recap(rate: 160) { $0.log.goesByFeel = true }
        #expect(byFeel.zoneTimes.isEmpty && byFeel.zoneNote == nil && byFeel.showsChart)
    }
}
