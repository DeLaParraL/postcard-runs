import Foundation
import Observation

@MainActor @Observable
public final class ProgressViewModel {
    public struct Week: Identifiable, Equatable, Sendable {
        public var id: Int { number }
        public var number: Int
        /// The best so far, so an easy week never looks like a step back.
        public var longestMinutes: Double
    }

    private let app: AppModel
    public init(app: AppModel) { self.app = app }

    public var longest: String { app.state.record.longestNonstop() > 0 ? Wording.minutes(app.state.record.longestNonstop()) : "Not yet" }

    public var weeks: [Week] {
        let record = app.state.record
        guard let first = record.firstRunDay else { return [] }
        var best = 0.0
        return (0...((app.today - first) / 7)).map { index in
            let start = first.adding(index * 7)
            best = max(best, record.longestNonstop(from: start, through: start.adding(6)))
            return Week(number: index + 1, longestMinutes: best)
        }
    }

    public var chartDescription: String {
        weeks.isEmpty ? "No runs yet" : "Longest run in minutes by week: " + weeks.map { "\(Int($0.longestMinutes))" }.joined(separator: ", ")
    }

    public var stage: Stage { app.state.profile.stage }
    /// The latest runs, newest first, for opening their recaps.
    public var recentRuns: [Day] {
        let days = Set(app.state.history.workouts.filter { $0.kind == .run && $0.day <= app.today }.map(\.day) + app.state.log.results.map(\.day))
        return Array(days.sorted(by: >).prefix(5))
    }

    public var thenAndNow: ThenAndNow? {
        ThenAndNow(history: app.state.history, log: app.state.log, today: app.today, usesHeartRate: app.state.log.goesByFeel != true)
    }

    public var runsFinished: Int { DayContext(today: app.today, profile: app.state.profile, log: app.state.log, history: app.state.history).runDays.count }
    public var goalName: String { app.state.profile.goal?.name ?? "" }
    public var goal: GoalProgress { GoalProgress(app.state, today: app.today) }
}

@MainActor @Observable
public final class PostcardsViewModel {
    private let app: AppModel
    public init(app: AppModel) { self.app = app }

    private var profile: RunnerProfile { app.state.profile }

    /// Newest first.
    public var earned: [Keepsake] {
        let stamps = datedStamps
        return profile.postcards.reversed().compactMap { earned in
            guard let card = PostcardCatalog.postcard(id: earned.id)?.earned(on: earned.day, title: earned.title) else { return nil }
            var five: [DatedStamp] = []
            let isStampCard = !PostcardCatalog.milestones.contains { $0.id == card.id }
            // A stamp card is earned on the day its fifth stamp lands.
            if isStampCard, let last = stamps.firstIndex(where: { $0.day == earned.day }), last % RunnerProfile.stampsPerPostcard == RunnerProfile.stampsPerPostcard - 1 {
                five = Array(stamps[(last - RunnerProfile.stampsPerPostcard + 1)...last])
            }
            return Keepsake(card: card, day: earned.day, stamps: five)
        }
    }

    public var upcoming: [Postcard] {
        var stampCard = profile.cardInProgress
        stampCard.how = "\(profile.stampsOnCard) of \(RunnerProfile.stampsPerPostcard) stamps"
        let have = Set(profile.postcards.map(\.id))
        let running = Array(PostcardCatalog.runningFirsts.filter { !have.contains($0.id) }.prefix(3))
        // Of the cards that count runs or stamps, only the next one, so the list never looks endless.
        let steady = PostcardCatalog.steadyFirsts.filter { !have.contains($0.id) }
        let next = ["runs-", "stamps-"].compactMap { kind in steady.first { $0.id.hasPrefix(kind) } }
        let rest = steady.filter { !$0.id.hasPrefix("runs-") && !$0.id.hasPrefix("stamps-") }
        // The next race, or the one on the calendar.
        let planned = profile.race.flatMap { PostcardCatalog.raceFinish($0.distance) }
        let races = PostcardCatalog.raceFinishes.filter { !have.contains($0.id) }
        let race = races.first { $0.id == planned?.id } ?? races.first
        let first = [stampCard] + [race].compactMap { $0 } + running
        return first + rest + next + PostcardCatalog.careFirsts.filter { !have.contains($0.id) }
    }

    /// Secret postcards not found yet. Only how many, so no screen can give one away.
    public var secretsLeft: Int {
        let have = Set(profile.postcards.map(\.id))
        return PostcardCatalog.secrets.filter { !have.contains($0.id) }.count
    }

    /// "12 of 57 postcards found". Later editions of a card don't count twice.
    public var progressLine: String {
        let all = Set((PostcardCatalog.milestones + PostcardCatalog.stampCards).map(\.id))
        return "\(all.intersection(profile.postcards.map(\.id)).count) of \(all.count) postcards found"
    }

    /// Only in December and January.
    public var year: YearInPostcards? { YearInPostcards(state: app.state, today: app.today) }

    // MARK: Stamp calendar

    private var datedStamps: [DatedStamp] { profile.stamps.map(DatedStamp.init) }

    /// The month on show, counted back from this one.
    public private(set) var monthsBack = 0

    public var month: StampMonth { StampMonth(monthsBack: monthsBack, from: app.today, stamps: datedStamps) }
    public var canGoBack: Bool { profile.stamps.first.map { $0.day < month.first } ?? false }
    public var canGoForward: Bool { monthsBack > 0 }
    public func goBack() { if canGoBack { monthsBack += 1 } }
    public func goForward() { if canGoForward { monthsBack -= 1 } }

    /// Counts what is there, and never what is missing.
    public var monthSummary: String {
        let stamps = month.stamps.count
        let cards = profile.postcards.filter { month.contains($0.day) }.count
        guard stamps > 0 || cards > 0 else { return "Your stamps will show up here" }
        return "\(stamps) \(stamps == 1 ? "stamp" : "stamps"), \(cards) \(cards == 1 ? "postcard" : "postcards")"
    }

    /// What the runner did for a stamp, and where it went.
    public func story(of stamp: DatedStamp) -> String {
        let did = switch stamp.source {
        case .run:
            if let minutes = minutes(of: .run, on: stamp.day) { "You ran, with \(minutes) minutes in all." } else { "You went for your run." }
        case .walk: "You went for a walk."
        case .strength: "You did your strength exercises."
        case .lesson: "You learned something new."
        case .rest: stamp.isGold ? "You listened to your body, and learned something too." : "You listened to your body and rested."
        }
        guard let index = profile.stamps.firstIndex(where: { $0.day == stamp.day }) else { return did }
        let size = RunnerProfile.stampsPerPostcard
        let last = index / size * size + size - 1
        let card = last < profile.stamps.count
            ? profile.postcards.last { earned in earned.day == profile.stamps[last].day && !PostcardCatalog.milestones.contains { $0.id == earned.id } }
                .flatMap { PostcardCatalog.postcard(id: $0.id) }
            : profile.cardInProgress
        guard let card else { return did }
        return "\(did) Stamp \(index % size + 1) of \(size) for \(card.name)."
    }

    private func minutes(of kind: WorkoutRecord.Kind, on day: Day) -> Int? {
        let total = app.state.history.workouts(kind, from: day, through: day).reduce(0) { $0 + $1.minutes }
        return total >= 1 ? Int(total.rounded()) : nil
    }
}

/// An earned postcard, with what goes on its back.
public struct Keepsake: Identifiable, Equatable, Sendable {
    public var card: Postcard
    public var day: Day
    /// The five stamps that earned it, or none for a first.
    public var stamps: [DatedStamp]
    public var id: String { card.id }

    public var backLine: String {
        guard let first = stamps.first else { return card.how }
        return "Five stamps, \(first.day.shortText) to \(day.shortText)"
    }
}

public struct DatedStamp: Identifiable, Equatable, Sendable {
    public var stamp: Stamp
    public var picture: DayPicture { stamp.picture }
    public var day: Day { stamp.day }
    public var source: Stamp.Source { stamp.source }
    public var isGold: Bool { stamp.isGold }
    public var id: Int { stamp.day.number }
}

/// One page of the stamp calendar.
public struct StampMonth: Equatable, Sendable {
    public var first: Day
    public var days: [Day]
    public var stamps: [Int: DatedStamp]

    init(monthsBack: Int, from today: Day, stamps all: [DatedStamp]) {
        let calendar = Day.utc
        let start = calendar.dateInterval(of: .month, for: today.date)!.start
        let month = calendar.date(byAdding: .month, value: -monthsBack, to: start)!
        let first = Day(month, calendar: calendar)
        self.first = first
        days = calendar.range(of: .day, in: .month, for: month)!.map { first.adding($0 - 1) }
        let lastDay = days[days.count - 1]
        stamps = Dictionary(all.filter { $0.day >= first && $0.day <= lastDay }.map { ($0.id, $0) }) { a, _ in a }
    }

    public func contains(_ day: Day) -> Bool { days.first! <= day && day <= days.last! }
    public func number(of day: Day) -> Int { day - first + 1 }

    /// Empty places before the 1st. Weeks start on Sunday in some countries and Monday in others.
    public func leadingBlanks(firstWeekday: Int) -> Int {
        (Day.utc.component(.weekday, from: first.date) - firstWeekday + 7) % 7
    }
}

@MainActor @Observable
public final class LearnViewModel {
    private let app: AppModel
    public init(app: AppModel) { self.app = app }

    public var suggested: Lesson { app.todaysLesson }
    public var suggestedNote: String {
        switch app.state.lessonPrize(today: app.today) {
        case .stamp: "Today's lesson earns your stamp."
        case .goldEdge: "Today's lesson gives your stamp a gold edge."
        case .none: "A short lesson for today."
        }
    }
    /// Newest first.
    public var saved: [Lesson] { app.state.profile.lessonsRead.reversed().compactMap(LessonLibrary.lesson(id:)) }
}

@MainActor @Observable
public final class LessonViewModel {
    public enum Step: Equatable, Sendable { case reading, question }

    public let lesson: Lesson
    public private(set) var step = Step.reading
    public private(set) var chosen: Int?
    private let app: AppModel

    public init?(id: String, app: AppModel) {
        guard let lesson = LessonLibrary.lesson(id: id) else { return nil }
        self.lesson = lesson
        self.app = app
    }

    public var isCorrect: Bool { chosen == lesson.question.correct }
    public var feedback: String? { chosen == nil ? nil : (isCorrect ? lesson.question.ifRight : lesson.question.ifWrong) }
    public var finishTitle: String {
        switch app.state.lessonPrize(today: app.today) {
        case .stamp: "Collect your stamp"
        case .goldEdge: "Add the gold edge"
        case .none: "Save this lesson"
        }
    }

    public func showQuestion() { step = .question }
    public func backToReading() { step = .reading }
    public func choose(_ index: Int) { if !isCorrect { chosen = index } }
    public func finish() { if isCorrect { app.finishLesson(lesson.id) } }
}
