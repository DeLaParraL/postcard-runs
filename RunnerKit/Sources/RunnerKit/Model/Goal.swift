import Foundation

public enum Goal: String, Codable, CaseIterable, Identifiable, Sendable {
    // Raw values are saved, so rename a case only by keeping its old value.
    case comfortable, feelBetter = "stayActive"
    case firstFiveK, tenK, halfMarathon, marathon
    case getFitter, runFarther

    public enum Group: String, CaseIterable, Identifiable, Sendable {
        case gentle, distance, improve
        public var id: String { rawValue }
        public var name: String {
            switch self {
            case .gentle: "Feel good"
            case .distance: "Train for a distance"
            case .improve: "Improve"
            }
        }
        public var goals: [Goal] { Goal.allCases.filter { $0.group == self } }
    }

    public var id: String { rawValue }

    public var group: Group {
        switch self {
        case .comfortable, .feelBetter: .gentle
        case .firstFiveK, .tenK, .halfMarathon, .marathon: .distance
        case .getFitter, .runFarther: .improve
        }
    }

    public var name: String {
        switch self {
        case .comfortable: "Get comfortable with running"
        case .feelBetter: "Feel better"
        case .firstFiveK: "Run my first 5K"
        case .tenK: "Train for a 10K"
        case .halfMarathon: "Train for a half marathon"
        case .marathon: "Train for a marathon"
        case .getFitter: "Build my VO2 max"
        case .runFarther: "Run farther"
        }
    }

    public var summary: String {
        switch self {
        case .comfortable: "Build up to easy running, at your pace"
        case .feelBetter: "Keep moving, with no distance to chase"
        case .firstFiveK: "5 km, or 3.1 miles"
        case .tenK: "10 km, or 6.2 miles"
        case .halfMarathon: "21.1 km, or 13.1 miles. New runners build up with a 10K first"
        case .marathon: "42.2 km, or 26.2 miles. Most people build up with shorter plans first"
        case .getFitter: "Grow your engine with a 12-week plan"
        case .runFarther: "Go a little longer, safely"
        }
    }

    /// For the middle of a sentence.
    public var shortName: String {
        switch self {
        case .firstFiveK: "5K"
        case .tenK: "10K"
        case .halfMarathon: "half marathon"
        case .marathon: "marathon"
        default: name
        }
    }

    /// The race distance, for goals that have one.
    public var kilometers: Double? {
        switch self {
        case .firstFiveK: 5
        case .tenK: 10
        case .halfMarathon: 21.0975
        case .marathon: 42.195
        default: nil
        }
    }
}

/// How the app grows with the runner.
public enum Stage: Int, Codable, Comparable, CaseIterable, Sendable {
    case runWalk, steady, build

    public static func < (a: Stage, b: Stage) -> Bool { a.rawValue < b.rawValue }

    public var name: String {
        switch self {
        case .runWalk: "Run and walk"
        case .steady: "Steady"
        case .build: "Build"
        }
    }

    public var summary: String {
        switch self {
        case .runWalk: "You are building up to 30 minutes without stopping."
        case .steady: "You can run 30 minutes. Now it becomes a habit."
        case .build: "You have a base, so one run a week can work toward your goal."
        }
    }
}
