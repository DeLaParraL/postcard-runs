import Foundation

public enum Goal: String, Codable, CaseIterable, Identifiable, Sendable {
    case firstFiveK, getFitter, runFarther, stayActive

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .firstFiveK: "Run my first 5K"
        case .getFitter: "Get fitter"
        case .runFarther: "Run farther"
        case .stayActive: "Feel good and stay active"
        }
    }

    public var summary: String {
        switch self {
        case .firstFiveK: "Build up to 5 km without stopping"
        case .getFitter: "Raise your fitness score over time"
        case .runFarther: "Go a little longer, safely"
        case .stayActive: "Keep moving, no targets"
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
