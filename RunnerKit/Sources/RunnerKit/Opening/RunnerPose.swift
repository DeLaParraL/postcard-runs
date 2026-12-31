import Foundation

/// One frame of the running figure on the opening screen, as joints to draw limbs between.
/// The figure faces right and is 1 tall. (0, 0) is the ground below the hips, and y points up.
public struct RunnerPose: Equatable, Sendable {
    public struct Point: Equatable, Sendable {
        public var x, y: Double
        /// A step from this point. The angle is in degrees: 0 is straight down and 90 is forward.
        func moved(_ length: Double, _ angle: Double) -> Point {
            Point(x: x + length * sin(angle * .pi / 180), y: y - length * cos(angle * .pi / 180))
        }
    }
    public struct Leg: Equatable, Sendable { public let hip, knee, ankle, heel, toe: Point }
    public struct Arm: Equatable, Sendable { public let shoulder, elbow, hand: Point }

    public let hip, chest, neck, head: Point
    public let nearLeg, farLeg: Leg
    public let nearArm, farArm: Arm

    /// - Parameter stride: How many strides the runner has taken. One stride is a step with each foot, so 1.25 looks the same as 0.25.
    public init(stride: Double) {
        let near = stride - stride.rounded(.down), far = (near + 0.5).truncatingRemainder(dividingBy: 1)
        // The body is lowest over a planted foot and highest with both feet in the air, twice per stride.
        hip = Point(x: 0, y: 0.511 + 0.022 * cos(4 * .pi * (near - 0.42)))
        chest = hip.moved(0.24, 180 - Self.lean)
        neck = hip.moved(0.315, 180 - Self.lean)
        head = neck.moved(0.095, 180 - Self.lean - 6)
        nearLeg = Self.leg(at: near, from: hip)
        farLeg = Self.leg(at: far, from: hip)
        let shoulder = hip.moved(0.285, 180 - Self.lean)
        nearArm = Self.arm(at: near, from: shoulder)
        farArm = Self.arm(at: far, from: shoulder)
    }

    private static let lean = 9.0

    /// One leg's stride: it lands at 0, pushes off near 0.32 and swings through until it lands again.
    private static let keys: [(time: Double, thigh: Double, knee: Double, foot: Double)] = [
        (0.00, 27, 14, 96), (0.15, 3, 36, 122), (0.25, -15, 28, 96), (0.33, -26, 18, 62), (0.45, -19, 66, 68),
        (0.58, 10, 104, 78), (0.72, 43, 100, 86), (0.86, 45, 52, 92),
    ]

    private static func leg(at time: Double, from hip: Point) -> Leg {
        let thigh = smooth(time) { $0.thigh }, shin = thigh - smooth(time) { $0.knee }, foot = shin + smooth(time) { $0.foot }
        let knee = hip.moved(0.245, thigh), ankle = knee.moved(0.235, shin)
        let heel = ankle.moved(0.03, foot - 125)
        return Leg(hip: hip, knee: knee, ankle: ankle, heel: heel, toe: ankle.moved(0.105, foot - 14))
    }

    /// Arms swing against the leg on their own side, bent at about a right angle.
    private static func arm(at time: Double, from shoulder: Point) -> Arm {
        let swing = cos(2 * .pi * (time - 0.93))
        let upper = -14 - 42 * swing, elbow = shoulder.moved(0.155, upper)
        return Arm(shoulder: shoulder, elbow: elbow, hand: elbow.moved(0.145, upper + 98 - 14 * swing))
    }

    /// A smooth curve through the key poses that joins up with itself, so the loop has no jump (Catmull-Rom).
    private static func smooth(_ time: Double, _ value: ((time: Double, thigh: Double, knee: Double, foot: Double)) -> Double) -> Double {
        let count = keys.count
        let index = keys.lastIndex { $0.time <= time } ?? 0
        /// Keys before the first and after the last come from the strides on either side.
        func key(_ i: Int) -> (time: Double, value: Double) {
            let wrapped = (i + count) % count
            return (keys[wrapped].time + Double((i - wrapped) / count), value(keys[wrapped]))
        }
        let (a, b, c, d) = (key(index - 1), key(index), key(index + 1), key(index + 2))
        let span = c.time - b.time, t = (time - b.time) / span
        let slopeB = (c.value - a.value) / (c.time - a.time) * span, slopeC = (d.value - b.value) / (d.time - b.time) * span
        let t2 = t * t, t3 = t2 * t
        return (2 * t3 - 3 * t2 + 1) * b.value + (t3 - 2 * t2 + t) * slopeB + (3 * t2 - 2 * t3) * c.value + (t3 - t2) * slopeC
    }
}
