import Foundation

/// What the opening screen shows at each moment. It has a fixed, short length and never waits for the app to load,
/// so it can't hold anyone up. The app gets ready behind it.
public struct OpeningTimeline: Equatable, Sendable {
    /// With Reduce Motion on, a still picture fades in and out and nothing moves across the screen.
    public let reduceMotion: Bool

    public init(reduceMotion: Bool) { self.reduceMotion = reduceMotion }

    /// Seconds until the app is fully in view.
    public var length: Double { reduceMotion ? 0.9 : 1.7 }
    /// Seconds the picture takes to fade away and show the app. A tap starts this early.
    public static let fadeOut = 0.3

    public struct Frame: Equatable, Sendable {
        /// 0 is the plain color of Apple's launch screen, 1 is the full picture.
        public var picture: Double
        /// Strides taken so far, for `RunnerPose`.
        public var stride: Double
        /// Where the runner is: 0 is the middle, -1 is just past the left edge and 1 just past the right.
        public var place: Double
    }

    public func frame(at seconds: Double) -> Frame {
        let time = min(max(seconds, 0), length)
        if reduceMotion { return Frame(picture: Self.ease(time / 0.25), stride: 0.45, place: 0) }
        // Runs in, holds the middle in front of the sun, then runs on ahead.
        let arriving = Self.ease(time / 0.7), leaving = max(0, (time - 1.15) / (length - 1.15))
        return Frame(picture: Self.ease(time / 0.3), stride: time / 0.68, place: arriving - 1 + leaving * leaving)
    }

    private static func ease(_ value: Double) -> Double {
        let x = min(max(value, 0), 1)
        return 1 - (1 - x) * (1 - x)
    }
}

/// Counts the seconds the runner could really see. While the app loads its first screen, frames can stall for a moment,
/// and on an ordinary clock the animation would jump ahead and lose its start.
public struct OpeningClock: Equatable, Sendable {
    public private(set) var elapsed = 0.0
    private var last: Date?
    /// The most one frame can move the picture forward.
    private static let longestStep = 0.05

    public init() {}

    public mutating func tick(_ now: Date) {
        if let last { elapsed += min(max(now.timeIntervalSince(last), 0), Self.longestStep) }
        last = now
    }
}
