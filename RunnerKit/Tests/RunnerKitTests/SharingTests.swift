import Foundation
import Testing
@testable import RunnerKit

@Suite struct Comparing {
    let today = Day(Date())
    private func run(_ ago: Int, rate: Double?, pace: Double = 7, minutes: Double = 30, nonstop: Double? = nil) -> WorkoutRecord {
        WorkoutRecord(day: today.adding(-ago), kind: .run, minutes: minutes, kilometers: minutes / pace,
                      stretch: nonstop.map { RunStretch(minutes: $0, kilometers: $0 / 7) }, averageHeartRate: rate)
    }
    private func compare(_ runs: [WorkoutRecord], log: TrainingLog = TrainingLog(), heart: Bool = true) -> ThenAndNow? {
        ThenAndNow(history: HealthHistory(workouts: runs), log: log, today: today, usesHeartRate: heart)
    }

    @Test func aLowerHeartRateAtTheSamePaceShows() throws {
        let result = try #require(compare([run(100, rate: 160), run(95, rate: 162), run(10, rate: 150), run(4, rate: 152)]))
        #expect(result.story == .easierHeart && result.isBetter && result.explanation.contains("about 10 times"))
        #expect(result.rows.first?.name == "Average heart rate")
    }
    @Test func aSmallChangeIsNotCalledProgress() {
        #expect(compare([run(100, rate: 155), run(95, rate: 155), run(10, rate: 153), run(4, rate: 152)])?.story == .steady)
    }
    @Test func aHigherHeartRateIsExplainedKindly() {
        let result = compare([run(100, rate: 145), run(95, rate: 146), run(10, rate: 156), run(4, rate: 157)])
        #expect(result?.story == .higherHeart && result?.isBetter == false && result?.explanation.contains("doesn't mean you're losing fitness") == true)
    }
    /// One hot day must not turn into good or bad news.
    @Test func oneOddRunDecidesNothing() {
        #expect(compare([run(100, rate: 190), run(10, rate: 150), run(4, rate: 150)]) == nil)
        #expect(compare([run(100, rate: 190), run(96, rate: 152), run(92, rate: 151), run(10, rate: 150), run(4, rate: 150)])?.story == .steady)
    }
    @Test func onlyAlikeRunsAreCompared() {
        #expect(compare([run(100, rate: 160, pace: 9), run(95, rate: 160, pace: 9), run(10, rate: 140), run(4, rate: 140)]) == nil, "slower then")
        #expect(compare([run(100, rate: 160, minutes: 90), run(95, rate: 160, minutes: 90), run(10, rate: 140), run(4, rate: 140)]) == nil, "much longer then")
    }
    @Test func hardSessionsAreLeftOut() {
        var log = TrainingLog()
        let hard = VO2MaxPlan.weeks[0].session(week: 0)
        log.results = [100, 95].map { RunResult(day: today.adding(-$0), run: hard, finishedEveryPart: true, feeling: .good) }
        let runs = [run(100, rate: 172), run(95, rate: 172), run(10, rate: 150), run(4, rate: 150)]
        #expect(compare(runs, log: log)?.story != .easierHeart)
    }
    @Test func itWaitsTwoMonths() {
        #expect(compare([]) == nil)
        #expect(compare([run(50, rate: 165), run(48, rate: 165), run(3, rate: 140), run(1, rate: 140)]) == nil)
        #expect(compare([run(56, rate: 165), run(54, rate: 165), run(3, rate: 140), run(1, rate: 140)]) != nil)
    }
    @Test func goingByFeelHidesHeartRateButKeepsTheRest() {
        let runs = [run(100, rate: 165, nonstop: 3), run(95, rate: 165, nonstop: 4), run(10, rate: 145, nonstop: 24), run(4, rate: 145, nonstop: 25)]
        let result = compare(runs, heart: false)
        #expect(result?.story == .longer && result?.rows.contains { $0.name.contains("heart") } == false && result?.explanation.contains("21 minutes") == true)
        #expect(compare(runs)?.story == .easierHeart)
    }
}

@Suite struct Routes {
    private func place(_ east: Double, _ north: Double, latitude: Double = 41, longitude: Double = -87) -> RoutePoint {
        RoutePoint(latitude: latitude + north / 111_320, longitude: longitude + east / (111_320 * cos(latitude * .pi / 180)))
    }
    private var outAndBack: [RoutePoint] { (Array(0...200) + (0..<200).reversed()).map { place(Double($0) * 10, 0) } }

    @Test func theEndsAreCutOff() throws {
        // 2 km east and 2 km back: the drawing must reach the turn but not the last 200 meters to the door.
        let mark = outAndBack.map { $0 }
        let art = try #require(RouteArt(mark))
        #expect(art.points.allSatisfy { (0...1).contains($0.x) && (0...1).contains($0.y) })
        // What is left spans 1.8 km, so both ends sit together at the left edge.
        #expect(art.points.first!.x < 0.02 && art.points.last!.x < 0.02 && art.points.contains { $0.x > 0.99 })
    }
    @Test func aDoorPassedOnTheWayBackIsHiddenToo() throws {
        // A tight loop near the door at the start, then a long way off.
        let near = (0...60).map { place(50 * cos(Double($0) / 60 * 2 * .pi) - 50, 50 * sin(Double($0) / 60 * 2 * .pi)) }
        let away = (1...300).map { place(Double($0) * 10, 0) }
        let art = try #require(RouteArt(near + away))
        #expect(art.points.count < RouteArt.pointCount)
    }
    @Test func shortBrokenOrStillRoutesGiveNothing() {
        #expect(RouteArt([]) == nil && RouteArt([place(0, 0)]) == nil)
        #expect(RouteArt((0...70).map { place(Double($0) * 10, 0) }) == nil, "700 meters is too short once the ends are gone")
        #expect(RouteArt(Array(repeating: place(5, 5), count: 500)) == nil)
    }
    @Test func theShapeKeepsItsProportions() throws {
        let wide = try #require(RouteArt((0...300).map { place(Double($0) * 10, sin(Double($0) / 20) * 100) }))
        let heights = wide.points.map(\.y)
        #expect(heights.max()! - heights.min()! < 0.12, "a long flat route stays long and flat")
        let far = try #require(RouteArt((0...300).map { place(Double($0) * 10, 0, longitude: 179.99) }.map { RoutePoint(latitude: $0.latitude, longitude: $0.longitude > 180 ? $0.longitude - 360 : $0.longitude) }))
        #expect(far.points.first!.x < 0.02 && far.points.last!.x > 0.98, "crossing the date line changes nothing")
    }
}

@MainActor @Suite struct Sending {
    @Test func routesNeedTheirOwnYes() async {
        let services = SampleServices(.freshMorning), app = services.makeApp()
        await app.refresh()
        let routes = RoutePostcardsViewModel(app: app)
        await routes.load()
        #expect(routes.canOffer && !routes.isOn && routes.runs.isEmpty)
        #expect(await app.routeArt(of: app.state.history.workouts[0]) == nil)
        await routes.turnOn()
        #expect(routes.runs.count == 8 && routes.runs.first!.day > routes.runs.last!.day)
        await routes.load(only: routes.runs[2].day)
        #expect(routes.runs.count == 1)
        await app.setUsesRoutes(false)
        await routes.load()
        #expect(routes.runs.isEmpty)
        services.hasRoutes = false
        await routes.turnOn()
        #expect(routes.runs.isEmpty && routes.hasLoaded)
        services.log.usesHealth = false
        #expect(!RoutePostcardsViewModel(app: services.makeApp()).canOffer)
    }
    /// Lily tapped "Draw my routes" and nothing seemed to happen. Every ending now says something.
    @Test func turningOnRoutesNeverEndsInSilence() async {
        let services = SampleServices(.freshMorning), app = services.makeApp()
        await app.refresh()
        let routes = RoutePostcardsViewModel(app: app)
        services.routeAccessError = .notAllowed
        await routes.turnOn()
        #expect(!routes.isOn && !routes.isTurningOn && routes.note == RoutePostcardsViewModel.notAsked)
        services.routeAccessError = nil
        services.routeError = .notAllowed
        await routes.turnOn()
        #expect(routes.isOn && routes.note == RoutePostcardsViewModel.failed)
        services.routeError = nil
        services.hasRoutes = false
        await routes.load()
        #expect(routes.note == RoutePostcardsViewModel.missing)
        services.hasRoutes = true
        await routes.load()
        #expect(routes.note == nil && routes.runs.count == 8)
    }
    @Test func aRecapSaysWhyItsRunHasNoPicture() async throws {
        let services = SampleServices(.freshMorning), app = services.makeApp()
        services.recordRun(minutes: 30)
        await app.refresh()
        services.hasRoutes = false
        let recap = RoutePostcardsViewModel(app: app, day: app.today)
        await recap.load()
        #expect(recap.recapNote == nil, "routes are still off")
        await recap.turnOn()
        #expect(recap.recapNote == RoutePostcardsViewModel.missing, "older runs with routes don't hide it")
        let older = RoutePostcardsViewModel(app: app, day: try #require(app.state.history.workouts.map(\.day).min()))
        await older.load()
        #expect(older.note != nil && older.recapNote == nil, "an old recap doesn't keep asking")
        services.hasRoutes = true
        await recap.load()
        #expect(recap.recapNote == nil && recap.run(on: app.today) != nil)
        services.health.workouts.removeAll { $0.day == app.today }
        services.recordRun(minutes: 5)
        await app.refresh()
        await recap.load()
        #expect(recap.recapNote == RoutePostcardsViewModel.tooShort)
    }
    @Test func placesAreNeverSaved() async throws {
        let services = SampleServices(.collector), app = services.makeApp()
        await app.refresh()
        await RoutePostcardsViewModel(app: app).load()
        app.setGoesByFeel(false)
        for data in [try JSONEncoder().encode(services.log), try JSONEncoder().encode(services.profile)] {
            let text = String(decoding: data, as: UTF8.self).lowercased()
            #expect(!text.contains("latitude") && !text.contains("points"))
        }
    }
    @Test func numbersStayOffUntilAsked() async throws {
        let app = SampleServices(.collector).makeApp()
        await app.refresh()
        let routes = RoutePostcardsViewModel(app: app)
        await routes.load()
        let card = PostcardShareModel(run: try #require(routes.runs.first))
        #expect(card.numbersLine == nil && !card.numbers.isEmpty && !card.spoken.contains("km"))
        card.addsNumbers = true
        #expect(card.numbersLine?.contains("km") == true && !card.spoken.contains("bpm"))
        card.message = "  " + String(repeating: "a", count: 200)
        #expect(card.message.count == PostcardShareModel.longestMessage && card.trimmedMessage.hasPrefix("a"))
        #expect(PostcardShareModel(card: PostcardCatalog.milestones[0]).numbers.isEmpty)
    }
    @Test func theSampleRunnerSeesTheirProgress() async {
        let app = SampleServices(.weekNine).makeApp()
        await app.refresh()
        #expect(ProgressViewModel(app: app).thenAndNow?.story == .easierHeart, "\(String(describing: ProgressViewModel(app: app).thenAndNow))")
        let new = SampleServices(.firstDay).makeApp()
        #expect(ProgressViewModel(app: new).thenAndNow == nil)
    }
}
