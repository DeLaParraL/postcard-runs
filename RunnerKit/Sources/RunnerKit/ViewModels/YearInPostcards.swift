import Foundation
import Observation

/// Looks back at one calendar year. It counts what is there and never mentions what is missing.
public struct YearInPostcards: Equatable, Sendable {
    public struct Fact: Identifiable, Equatable, Sendable {
        public var id: String { name }
        public var name: String
        public var value: String
        public var symbol: String
    }

    public let year: Int
    /// In the order they were earned.
    public let postcards: [EarnedPostcard]
    public let stamps: [Stamp]
    /// Every run the Watch recorded that year, so a new runner's earlier runs count too.
    let runs: [WorkoutRecord]
    /// The app reads one year of runs, so in January the first weeks of last year are already out of reach.
    let isPartial: Bool

    /// The year worth looking back at: this one in December, and the one that just ended in January.
    static func year(on today: Day) -> Int? {
        let parts = Day.utc.dateComponents([.year, .month], from: today.date)
        switch parts.month {
        case 12: return parts.year
        case 1: return parts.year.map { $0 - 1 }
        default: return nil
        }
    }

    /// Nil outside December and January, and for a year without a single stamp.
    public init?(state: RunnerState, today: Day) {
        guard let year = Self.year(on: today) else { return nil }
        func isInYear(_ day: Day) -> Bool { day <= today && Day.utc.component(.year, from: day.date) == year }
        self.year = year
        isPartial = Day.utc.component(.year, from: today.date) != year
        stamps = state.profile.stamps.filter { isInYear($0.day) }.sorted { $0.day < $1.day }
        postcards = state.profile.postcards.filter { isInYear($0.day) }
        runs = state.history.workouts.filter { $0.kind == .run && isInYear($0.day) }
        if stamps.isEmpty { return nil }
    }

    public var title: String { "My \(year) in postcards" }

    /// Safe to share: these say nothing about the runner's body.
    public var facts: [Fact] {
        var facts = [Fact(name: stamps.count == 1 ? "day you showed up" : "days you showed up", value: "\(stamps.count)", symbol: "calendar")]
        if !postcards.isEmpty { facts.append(Fact(name: postcards.count == 1 ? "postcard found" : "postcards found", value: "\(postcards.count)", symbol: "photo.on.rectangle.angled")) }
        let ran = count(.run), rested = count(.rest), learned = stamps.filter { $0.source == .lesson || $0.isGold }.count
        if ran > 0 { facts.append(Fact(name: ran == 1 ? "run from your plan" : "runs from your plan", value: "\(ran)", symbol: "figure.run")) }
        if rested > 0 { facts.append(Fact(name: rested == 1 ? "day you listened to your body" : "days you listened to your body", value: "\(rested)", symbol: "moon.stars.fill")) }
        if learned > 0 { facts.append(Fact(name: learned == 1 ? "day you learned something" : "days you learned something", value: "\(learned)", symbol: "book.fill")) }
        return facts
    }
    private func count(_ source: Stamp.Source) -> Int { stamps.filter { $0.source == source }.count }

    /// Distance and time, which stay private unless the runner adds them.
    public var numbers: [String] {
        guard !runs.isEmpty else { return [] }
        let kilometers = runs.compactMap(\.kilometers).reduce(0, +), hours = runs.reduce(0) { $0 + $1.minutes } / 60
        var numbers: [String] = []
        if kilometers >= 1 { numbers.append("\(Int(kilometers))\(isPartial ? "+" : "") km") }
        if hours >= 1 { numbers.append("\(Int(hours))\(isPartial ? "+" : "") \(Int(hours) == 1 && !isPartial ? "hour" : "hours") of running") }
        return numbers
    }

    /// The month with the most stamps. Nil when only one month has any, since that says nothing.
    public var brightestMonth: String? {
        let months = Dictionary(grouping: stamps) { Day.utc.component(.month, from: $0.day.date) }.mapValues(\.count)
        guard months.count > 1, let best = months.max(by: { ($0.value, $0.key) < ($1.value, $1.key) }) else { return nil }
        return stamps.first { Day.utc.component(.month, from: $0.day.date) == best.key }?.day.monthName
    }

    /// Up to nine cards, spread across the year from the first to the last.
    public var collage: [Postcard] {
        let cards = postcards.compactMap { PostcardCatalog.postcard(id: $0.id) }
        guard cards.count > 9 else { return cards }
        return (0..<9).map { cards[$0 * (cards.count - 1) / 8] }
    }
}

/// The year on its way to a friend. Distance and time are off until the runner adds them.
@MainActor @Observable
public final class YearShareModel {
    public let year: YearInPostcards
    public var addsNumbers = false
    public init(year: YearInPostcards) { self.year = year }

    /// A secret postcard stays a secret in the shared picture, so nobody's surprise is spoiled.
    public var tiles: [Postcard?] { year.collage.map { $0.isSecret ? nil : $0 } }
    public var hasSecrets: Bool { tiles.contains(nil) }
    public var lines: [String] {
        year.facts.prefix(2).map { "\($0.value) \($0.name.replacingOccurrences(of: "you showed", with: "I showed"))" }
            + (addsNumbers && !year.numbers.isEmpty ? [year.numbers.joined(separator: ", ")] : [])
    }
    public var spoken: String { ([year.title] + lines).joined(separator: ". ") }
}
