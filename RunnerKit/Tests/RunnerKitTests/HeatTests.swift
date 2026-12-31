import Foundation
import Testing
@testable import RunnerKit

private let calendar = Calendar.current
private let midnight = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_780_000_000))
private func at(_ hour: Int, _ minute: Int = 0) -> Date { midnight.addingTimeInterval(Double(hour * 60 + minute) * 60) }
private let credit = WeatherCredit(name: "Apple Weather", mark: nil, legalPage: URL(string: "https://example.com")!)

/// Dry enough that the heat index stays close to the temperature given for each hour.
private func forecast(stormy: Set<Int> = [], _ fahrenheit: (Int) -> Double) -> DayForecast {
    DayForecast(hours: (0..<24).map { hour in
        .init(start: at(hour), conditions: Conditions(celsius: (fahrenheit(hour) - 32) * 5 / 9, humidity: 0.4), isStormy: stormy.contains(hour))
    }, fetched: midnight, credit: credit)
}

@Suite struct Heat {
    private func advice(_ now: Date, minutes: Int = 30, stormy: Set<Int> = [], _ fahrenheit: (Int) -> Double) -> HeatAdvice? {
        HeatAdvisor().advice(forecast(stormy: stormy, fahrenheit), minutes: minutes, now: now)
    }

    /// Values from the National Weather Service's own chart, which rounds and is good to about a degree.
    @Test(arguments: [(80.0, 0.4, 80.0), (90, 0.5, 95), (90, 0.7, 105), (100, 0.4, 109), (86, 0.9, 105), (110, 0.4, 136)])
    func heatIndexMatchesTheChart(fahrenheit: Double, humidity: Double, chart: Double) {
        #expect(abs(Conditions(celsius: (fahrenheit - 32) * 5 / 9, humidity: humidity).feelsLike - chart) < 1.5)
    }
    @Test func savedHumidityComesInTwoForms() {
        #expect(Conditions(celsius: 25, savedHumidity: 0.52)?.humidity == 0.52)
        #expect(Conditions(celsius: 25, savedHumidity: 52)?.humidity == 0.52)
        #expect(Conditions(celsius: 25, savedHumidity: 5200) == nil && Conditions(celsius: 25, savedHumidity: -1) == nil)
    }
    @Test func aCoolDaySaysNothing() { #expect(advice(at(9)) { _ in 60 } == nil) }
    @Test func aCoolMorningWarnsAboutLater() throws {
        let advice = try #require(advice(at(7)) { $0 < 11 ? 65 : 95 })
        #expect(advice.level == .mild && advice.peak > 90)
        #expect(advice.hotFrom == at(11))
        #expect(self.advice(at(7), minutes: 90) { $0 < 11 ? 65 : 95 }?.hotFrom == at(10), "a long run has to be over before the heat")
    }
    @Test func aHotDayFindsACoolerHour() {
        let day: (Int) -> Double = { $0 < 18 ? 98 : 70 }
        #expect(advice(at(14), day)?.level == .tooHot)
        #expect(advice(at(14), day)?.coolerStart == at(18))
        #expect(advice(at(14), stormy: [18], day)?.coolerStart == at(19), "never suggests running in a storm")
        #expect(advice(at(14)) { $0 < 21 ? 98 : 70 }?.coolerStart == nil, "too late in the evening to suggest")
        #expect(advice(at(14)) { $0 < 18 ? 98 : 85 }?.coolerStart == nil, "still hot isn't cooler enough")
    }
    @Test func aRunThatReachesIntoTheHeatCounts() {
        #expect(advice(at(10, 30), minutes: 20) { $0 < 11 ? 65 : 95 }?.level == .mild)
        #expect(advice(at(10, 30), minutes: 40) { $0 < 11 ? 65 : 95 }?.level == .tooHot)
    }
    @Test func anOldForecastSaysNothing() { #expect(advice(at(33)) { _ in 100 } == nil) }
    @Test func temperaturesFollowTheRegion() {
        #expect(HeatViewModel.temperature(86, us: true) == "86°F" && HeatViewModel.temperature(86, us: false) == "30°C")
    }
}

@Suite struct HardRuns {
    private func state(_ history: HealthHistory = normalHistory(runsDaysAgo: [0, 3, 5]), run: PlannedRun = RunPlanner.easy(30), edit: (inout TrainingLog) -> Void = { _ in }) -> RunnerState {
        var state = RunnerState(history: history)
        state.log.results = [result(daysAgo: 0, run, feeling: .veryHard)]
        edit(&state.log)
        return state
    }
    private let hot = Conditions(celsius: 32, humidity: 0.5)

    @Test func anOrdinaryDayHasNoReasons() {
        #expect(state().hardRunReasons(on: today, conditions: Conditions(celsius: 12, humidity: 0.5)).isEmpty)
        #expect(state().hardRunReasons(on: today, conditions: nil).isEmpty)
    }
    @Test func heatComesFirstAndThreeAreEnough() {
        let history = normalHistory(runsDaysAgo: [0, 1, 3], sleep: 5, restingYesterday: 72)
        let reasons = state(history).hardRunReasons(on: today, conditions: hot)
        #expect(reasons.count == 3)
        #expect(reasons.first == .heat(feelsLike: hot.feelsLike))
        #expect(reasons[1] == .shortSleep(hours: 5) && reasons[2] == .ranDayBefore)
    }
    @Test func theRunnersOwnAnswerCountsForSleep() {
        let reasons = state(normalHistory(runsDaysAgo: [0, 3], sleep: nil)) { $0.sleptEnough[today] = false }.hardRunReasons(on: today, conditions: nil)
        #expect(reasons == [.shortSleep(hours: nil)])
    }
    @Test func aBusyDayBeforeCounts() {
        var history = normalHistory(runsDaysAgo: [0, 3])
        for ago in 1..<35 { history.activeMinutes[today.adding(-ago)] = 30 }
        #expect(state(history).hardRunReasons(on: today, conditions: nil).isEmpty)
        history.activeMinutes[today.adding(-1)] = 80
        #expect(state(history).hardRunReasons(on: today, conditions: nil) == [.activeDayBefore(minutes: 80, usual: 30)])
    }
    @Test func aBigWeekNeedsAUsualWeek() {
        #expect(state(normalHistory(runsDaysAgo: [0, 2, 4, 6, 9, 16, 23])).hardRunReasons(on: today, conditions: nil) == [.bigWeek(minutes: 120, usual: 22.5)])
        #expect(state(normalHistory(runsDaysAgo: [0, 2, 4, 6])).hardRunReasons(on: today, conditions: nil).isEmpty, "a new runner has no usual week")
    }
    @Test func hardRepeatsAndBreaksExplainThemselves() {
        var repeats = RunPlanner.easy(30)
        repeats.style = .faster
        #expect(state(run: repeats).hardRunReasons(on: today, conditions: nil) == [.hardByDesign])
        #expect(state(normalHistory(runsDaysAgo: [0, 12])).hardRunReasons(on: today, conditions: nil) == [.backAfterBreak(days: 12)])
    }
}

@MainActor @Suite struct HeatScreens {
    private func open(_ sample: SampleData = .freshMorning, high: Double, uses: Bool = true) async -> (AppModel, SampleServices) {
        let services = SampleServices(sample)
        services.high = high
        services.log.usesWeather = uses ? true : nil
        let app = services.makeApp()
        await app.refresh()
        return (app, services)
    }
    private var afternoon: Date { Calendar.current.date(bySettingHour: 14, minute: 0, second: 0, of: Date())! }

    @Test func nothingIsFetchedUntilTheRunnerAgrees() async {
        let (app, services) = await open(high: 100, uses: false)
        let heat = HeatViewModel(app: app, now: { afternoon })
        #expect(services.weatherRequests == 0 && heat.line == nil && heat.canOffer)
        await app.setUsesWeather(true)
        #expect(services.weatherRequests == 1 && !heat.canOffer)
        #expect(heat.kicker == "Too hot outside right now")
        #expect(heat.line?.contains("too hot to run outside") == true && !heat.hours.isEmpty)
        await app.refresh()
        #expect(services.weatherRequests == 1, "a fresh forecast is used again")
        await app.setUsesWeather(false)
        #expect(app.forecast == nil && heat.line == nil && !heat.canOffer)
    }
    @Test func heatNeverChangesThePlanOrSpeaksOverAHealthWarning() async {
        let (hot, _) = await open(high: 104), (cool, _) = await open(high: 60)
        #expect(hot.guidance == cool.guidance)
        await hot.answer(.emergency)
        #expect(HeatViewModel(app: hot, now: { afternoon }).line == nil)
        let (tired, services) = await open(.tiredMorning, high: 104)
        #expect(HeatViewModel(app: tired, now: { afternoon }).line == nil && services.weatherRequests == 0, "no location is used on a rest day")
    }
    @Test func hardRepeatsWaitForACoolerDay() async {
        let (app, _) = await open(.vo2Plan, high: 82)
        #expect(HeatViewModel(app: app, now: { afternoon }).line?.contains("too warm for hard repeats") == true)
    }
    @Test func aFailedForecastStaysQuiet() async {
        let (app, services) = await open(high: 100)
        services.weatherProblem = .notAllowed
        await app.setUsesWeather(true)
        #expect(app.forecast == nil && app.errorMessage == nil && app.weatherProblem == .notAllowed)
        #expect(HeatViewModel(app: app).statusText.contains("location"))
    }
    @Test func theRecapExplainsAToughRun() async {
        let (app, services) = await open(high: 72, uses: false)
        services.health.sleepHours[app.today] = 6.5
        services.recordRun(minutes: 30)
        await app.refresh()
        app.finishRun(finishedEveryPart: true, feeling: .veryHard)
        let hard = HardRunViewModel(day: app.today, app: app)
        #expect(hard.isShown && hard.rows(RunDetail()).isEmpty)
        #expect(hard.missing(RunDetail()) == "There's no weather information for this run.")
        var detail = RunDetail()
        detail.conditions = Conditions(celsius: 32, humidity: 0.5)
        #expect(hard.rows(detail).count == 1 && hard.missing(detail) == nil && hard.credit(detail) == nil)
        await app.answer(.emergency)
        #expect(hard.rows(detail).isEmpty && hard.summary(detail) == nil, "a health warning is never explained away")
    }
    @Test func theForecastFillsInForARunWithoutWeather() async {
        let (app, services) = await open(high: 100)
        services.recordRun(minutes: 30)
        await app.refresh()
        app.finishRun(finishedEveryPart: true, feeling: .veryHard)
        var detail = RunDetail()
        detail.middle = afternoon
        let hard = HardRunViewModel(day: app.today, app: app)
        #expect(hard.rows(detail).first?.symbol == "sun.max.fill" && hard.credit(detail) != nil)
    }
    @Test func aTreadmillRunHasNoWeather() async {
        let (app, services) = await open(high: 104)
        let heat = HeatViewModel(app: app, now: { afternoon })
        #expect(heat.line != nil)
        app.setUsesTreadmill(true)
        #expect(heat.line == nil)
        services.recordRun(minutes: 30)
        await app.refresh()
        app.finishRun(finishedEveryPart: true, feeling: .veryHard)
        var detail = RunDetail()
        detail.conditions = Conditions(celsius: 32, humidity: 0.5)
        let hard = HardRunViewModel(day: app.today, app: app)
        #expect(hard.rows(detail).isEmpty && hard.missing(detail) == nil)
    }
    @Test func anEasyRunIsLeftAlone() async {
        let (app, services) = await open(high: 72)
        services.recordRun(minutes: 30)
        await app.refresh()
        app.finishRun(finishedEveryPart: true, feeling: .good)
        #expect(!HardRunViewModel(day: app.today, app: app).isShown)
    }
}
