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

    private var trend: FitnessTrend { FitnessTrend(readings: app.state.history.vo2Max, today: app.today, settings: app.state.engine.settings) }
    public var fitnessScore: String { trend.headline }
    public var fitnessExplanation: String { trend.explanation }
    public var stage: Stage { app.state.profile.stage }
    public var runsFinished: Int { DayContext(today: app.today, profile: app.state.profile, log: app.state.log, history: app.state.history).runDays.count }
    public var goalName: String { app.state.profile.goal?.name ?? "" }
    public var goal: GoalProgress { GoalProgress(app.state, today: app.today) }
}

@MainActor @Observable
public final class PostcardsViewModel {
    private let app: AppModel
    public init(app: AppModel) { self.app = app }

    /// Newest first.
    public var earned: [Postcard] { app.state.profile.postcards.reversed().compactMap { PostcardCatalog.postcard(id: $0.id) } }

    public var upcoming: [Postcard] {
        var stampCard = app.state.profile.cardInProgress
        stampCard.how = "\(app.state.profile.stampsOnCard) of \(RunnerProfile.stampsPerPostcard) stamps"
        let have = Set(app.state.profile.postcards.map(\.id))
        return [stampCard] + PostcardCatalog.milestones.filter { !have.contains($0.id) }.prefix(3)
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
