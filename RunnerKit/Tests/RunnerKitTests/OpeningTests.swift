import Foundation
import Testing
@testable import RunnerKit

@Suite struct Opening {
    let moving = OpeningTimeline(reduceMotion: false), still = OpeningTimeline(reduceMotion: true)

    /// Someone ready to run must never wait for it.
    @Test func itIsShort() {
        #expect(moving.length < 2 && still.length < 1)
    }
    @Test func itStartsAsThePlainLaunchScreen() {
        #expect(moving.frame(at: 0).picture == 0 && still.frame(at: 0).picture == 0)
        #expect(moving.frame(at: -1) == moving.frame(at: 0))
    }
    @Test func theRunnerCrossesTheScreen() {
        #expect(moving.frame(at: 0).place == -1 && abs(moving.frame(at: 0.9).place) < 0.01)
        #expect(abs(moving.frame(at: moving.length).place - 1) < 0.001 && moving.frame(at: 99) == moving.frame(at: moving.length))
    }
    @Test func reduceMotionKeepsTheRunnerStill() {
        let frames = Swift.stride(from: 0, through: still.length, by: 0.05).map(still.frame)
        #expect(frames.allSatisfy { $0.place == 0 && $0.stride == frames[0].stride })
        #expect(frames.last?.picture == 1)
    }

    @Test func aStallDoesNotSkipAhead() {
        var clock = OpeningClock()
        let start = Date(timeIntervalSince1970: 0)
        for second in [0, 0.02, 1.02, 1.04] { clock.tick(start.addingTimeInterval(second)) }
        #expect(abs(clock.elapsed - 0.09) < 0.001)
    }

    /// No jump between one stride and the next, or anywhere within it.
    @Test func theStrideIsSmooth() {
        let poses = (0...400).map { RunnerPose(stride: Double($0) / 200) }
        for (a, b) in zip(poses, poses.dropFirst()) {
            #expect(hypot(b.nearLeg.toe.x - a.nearLeg.toe.x, b.nearLeg.toe.y - a.nearLeg.toe.y) < 0.03)
            #expect(hypot(b.nearArm.hand.x - a.nearArm.hand.x, b.nearArm.hand.y - a.nearArm.hand.y) < 0.03)
        }
    }
    /// Both feet leave the ground, which is what makes it running and not walking.
    @Test func itRunsAndDoesNotWalk() {
        func low(_ leg: RunnerPose.Leg) -> Double { min(leg.heel.y - 0.027, leg.toe.y - 0.019) }
        let poses = (0..<100).map { RunnerPose(stride: Double($0) / 100) }
        #expect(poses.contains { low($0.nearLeg) > 0.02 && low($0.farLeg) > 0.02 })
        #expect(poses.allSatisfy { low($0.nearLeg) > -0.03 && low($0.farLeg) > -0.03 })
    }
}
