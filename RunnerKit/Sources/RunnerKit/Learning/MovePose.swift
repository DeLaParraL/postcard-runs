import Foundation

/// A still figure doing a move, as joints to draw limbs between.
/// The figure is about 1 tall and (0, 0) is the ground. Angles are in degrees: 0 is straight down, 90 is right and 180 is up.
public struct MovePose: Equatable, Sendable {
    public struct Point: Equatable, Sendable {
        public var x, y: Double
        func moved(_ length: Double, _ angle: Double) -> Point {
            Point(x: x + length * sin(angle * .pi / 180), y: y - length * cos(angle * .pi / 180))
        }
    }
    public struct Leg: Equatable, Sendable {
        var thigh, shin, foot: Double
        init(_ thigh: Double, _ shin: Double, _ foot: Double) { (self.thigh, self.shin, self.foot) = (thigh, shin, foot) }
    }
    public struct Arm: Equatable, Sendable {
        var upper, lower: Double
        init(_ upper: Double, _ lower: Double) { (self.upper, self.lower) = (upper, lower) }
    }
    /// Something to hold or stand on. The number is how far right of the hips it is.
    public enum Prop: Equatable, Sendable { case chair(Double), wall(Double), post(Double), step(Double), stepWithRail(Double) }

    public struct Joints: Equatable, Sendable {
        public let torso, nearLeg, farLeg, nearArm, farArm: [Point]
        public let head: Point
        public var all: [Point] { torso + nearLeg + farLeg + nearArm + farArm + [head] }
    }

    public static let stepHeight = 0.13
    /// Half the thickness of a foot, so it rests on the ground line.
    static let sole = 0.03

    var torso: Double
    var head: Double?
    var near, far: Leg
    var nearArm, farArm: Arm
    /// Half the distance between the hips, for a figure seen from the front.
    var width = 0.0
    /// How far the near side is above the far side, for a figure lying on its side.
    var lift = 0.0
    /// The height of whatever the lowest foot stands on.
    var floor = 0.0
    public var prop: Prop?

    /// Figures seen from the front, or lying on their side, look at the person holding the phone.
    public var facesUs: Bool { width > 0 || lift > 0 }

    public var joints: Joints {
        func leg(_ hip: Point, _ leg: Leg) -> [Point] {
            let knee = hip.moved(0.245, leg.thigh), ankle = knee.moved(0.235, leg.shin)
            return [hip, knee, ankle, ankle.moved(0.09, leg.foot)]
        }
        func arm(_ shoulder: Point, _ arm: Arm) -> [Point] {
            let elbow = shoulder.moved(0.155, arm.upper)
            return [shoulder, elbow, elbow.moved(0.145, arm.lower)]
        }
        let hip = Point(x: 0, y: 0), chest = hip.moved(0.285, torso), side = width > 0 ? 0.075 : 0
        let parts = [leg(Point(x: width, y: lift), near), leg(Point(x: -width, y: 0), far),
                     arm(Point(x: chest.x + side, y: chest.y + lift), nearArm), arm(Point(x: chest.x - side, y: chest.y), farArm),
                     [hip, chest], [hip.moved(0.31, torso).moved(0.085, head ?? torso)]]
        // The lowest joint rests on the ground, so no pose can float.
        let rise = floor + Self.sole - parts.joined().map(\.y).min()!
        let placed = parts.map { $0.map { Point(x: $0.x, y: $0.y + rise) } }
        return Joints(torso: placed[4], nearLeg: placed[0], farLeg: placed[1], nearArm: placed[2], farArm: placed[3], head: placed[5][0])
    }
}

/// Drawn by hand from written descriptions of each move. A physical therapist should check them before release.
extension MovePose {
    static let squat = [
        MovePose(torso: 180, near: .init(0, 0, 90), far: .init(0, 0, 90), nearArm: .init(75, 85), farArm: .init(75, 85)),
        MovePose(torso: 142, near: .init(82, -22, 90), far: .init(78, -20, 90), nearArm: .init(88, 92), farArm: .init(88, 92)),
    ]
    static let squatEasier = [
        MovePose(torso: 180, near: .init(0, 0, 90), far: .init(0, 0, 90), nearArm: .init(75, 85), farArm: .init(75, 85), prop: .chair(-0.17)),
        MovePose(torso: 155, near: .init(88, -6, 90), far: .init(86, -6, 90), nearArm: .init(70, 85), farArm: .init(70, 85), prop: .chair(-0.05)),
    ]
    static let calfBent = [
        MovePose(torso: 180, near: .init(24, -24, 90), far: .init(24, -24, 90), nearArm: .init(8, 30), farArm: .init(8, 30)),
        MovePose(torso: 180, near: .init(24, -24, 42), far: .init(24, -24, 42), nearArm: .init(8, 30), farArm: .init(8, 30)),
    ]
    static let calfBentEasier = [
        MovePose(torso: 180, near: .init(18, -18, 90), far: .init(18, -18, 90), nearArm: .init(65, 100), farArm: .init(65, 100), prop: .wall(0.3)),
        MovePose(torso: 180, near: .init(18, -18, 55), far: .init(18, -18, 55), nearArm: .init(65, 95), farArm: .init(65, 95), prop: .wall(0.3)),
    ]
    static let bridge = [
        MovePose(torso: -90, head: -90, near: .init(145, 32, 90), far: .init(145, 32, 90), nearArm: .init(88, 90), farArm: .init(88, 90)),
        MovePose(torso: -55, head: -88, near: .init(105, 5, 90), far: .init(105, 5, 90), nearArm: .init(88, 90), farArm: .init(88, 90)),
    ]
    static let bridgeEasier = [
        MovePose(torso: -90, head: -90, near: .init(145, 32, 90), far: .init(145, 32, 90), nearArm: .init(88, 90), farArm: .init(88, 90)),
        MovePose(torso: -71, head: -88, near: .init(121, 17, 90), far: .init(121, 17, 90), nearArm: .init(88, 90), farArm: .init(88, 90)),
    ]
    static let plank = [
        MovePose(torso: 96, head: 100, near: .init(-84, -84, 12), far: .init(-84, -84, 12), nearArm: .init(0, 90), farArm: .init(0, 90)),
    ]
    static let plankEasier = [
        MovePose(torso: 107, head: 104, near: .init(-73, -92, -120), far: .init(-73, -92, -120), nearArm: .init(0, 90), farArm: .init(0, 90)),
    ]
    static let stepUp = [
        MovePose(torso: 172, near: .init(62, -8, 90), far: .init(0, 0, 90), nearArm: .init(-25, 30), farArm: .init(25, 70), prop: .step(0.13)),
        MovePose(torso: 180, near: .init(0, 0, 90), far: .init(0, 0, 90), nearArm: .init(5, 20), farArm: .init(5, 20), floor: 0.13, prop: .step(-0.12)),
    ]
    static let stepUpEasier = [
        MovePose(torso: 172, near: .init(62, -8, 90), far: .init(0, 0, 90), nearArm: .init(60, 75), farArm: .init(25, 70), prop: .stepWithRail(0.13)),
        MovePose(torso: 180, near: .init(0, 0, 90), far: .init(0, 0, 90), nearArm: .init(45, 75), farArm: .init(5, 20), floor: 0.13, prop: .stepWithRail(-0.12)),
    ]
    static let sideLeg = [
        MovePose(torso: -90, head: -93, near: .init(90, 90, 120), far: .init(90, 90, 120), nearArm: .init(80, 30), farArm: .init(-95, -95), lift: 0.05),
        MovePose(torso: -90, head: -93, near: .init(126, 126, 156), far: .init(90, 90, 120), nearArm: .init(80, 30), farArm: .init(-95, -95), lift: 0.05),
    ]
    static let sideLegEasier = [
        MovePose(torso: -90, head: -93, near: .init(90, 90, 120), far: .init(90, 90, 120), nearArm: .init(80, 30), farArm: .init(-95, -95), lift: 0.05),
        MovePose(torso: -90, head: -93, near: .init(109, 109, 139), far: .init(90, 90, 120), nearArm: .init(80, 30), farArm: .init(-95, -95), lift: 0.05),
    ]
    static let sidePlank = [
        MovePose(torso: 97, head: 99, near: .init(-83, -83, -60), far: .init(-83, -83, -60), nearArm: .init(180, 180), farArm: .init(0, 90), lift: 0.02),
    ]
    static let sidePlankEasier = [
        MovePose(torso: 107, head: 104, near: .init(-73, -91, -80), far: .init(-73, -91, -80), nearArm: .init(180, 180), farArm: .init(0, 90), lift: 0.02),
    ]
    static let calf = [
        MovePose(torso: 180, near: .init(0, 0, 90), far: .init(0, 0, 90), nearArm: .init(4, 14), farArm: .init(4, 14)),
        MovePose(torso: 180, near: .init(0, 0, 42), far: .init(0, 0, 42), nearArm: .init(4, 14), farArm: .init(4, 14)),
    ]
    static let calfEasier = [
        MovePose(torso: 180, near: .init(0, 0, 90), far: .init(0, 0, 90), nearArm: .init(65, 100), farArm: .init(65, 100), prop: .wall(0.3)),
        MovePose(torso: 180, near: .init(0, 0, 58), far: .init(0, 0, 58), nearArm: .init(65, 95), farArm: .init(65, 95), prop: .wall(0.3)),
    ]
    static let balance = [
        MovePose(torso: 180, near: .init(68, -8, 90), far: .init(0, 0, 90), nearArm: .init(55, 95), farArm: .init(4, 14), prop: .wall(0.32)),
    ]
    static let balanceEasier = [
        MovePose(torso: 180, near: .init(28, -22, 48), far: .init(0, 0, 90), nearArm: .init(55, 95), farArm: .init(55, 95), prop: .wall(0.32)),
    ]
    static let sideLunge = [
        MovePose(torso: 180, near: .init(26, 26, 90), far: .init(-26, -26, -90), nearArm: .init(-30, 60), farArm: .init(30, -60), width: 0.045),
        MovePose(torso: 166, near: .init(62, -14, 90), far: .init(-45, -45, -90), nearArm: .init(-20, 70), farArm: .init(45, 10), width: 0.045),
    ]
    static let kneeHug = [
        MovePose(torso: 180, near: .init(22, 10, 90), far: .init(-18, -22, 70), nearArm: .init(-20, 25), farArm: .init(20, 60)),
        MovePose(torso: 180, near: .init(128, -8, 80), far: .init(0, 0, 90), nearArm: .init(22, 98), farArm: .init(22, 98)),
    ]
    static let armSwing = [
        MovePose(torso: 180, near: .init(8, 4, 90), far: .init(-8, -4, -90), nearArm: .init(98, 100), farArm: .init(-98, -100), width: 0.045),
        MovePose(torso: 180, near: .init(8, 4, 90), far: .init(-8, -4, -90), nearArm: .init(-20, -108), farArm: .init(20, 108), width: 0.045),
    ]
    static let legForward = [
        MovePose(torso: 176, near: .init(-28, -62, 30), far: .init(0, 0, 90), nearArm: .init(-15, 20), farArm: .init(55, 85), prop: .post(0.27)),
        MovePose(torso: 184, near: .init(62, 48, 130), far: .init(0, 0, 90), nearArm: .init(-25, 10), farArm: .init(55, 85), prop: .post(0.27)),
    ]
    static let legSide = [
        MovePose(torso: 180, near: .init(42, 42, 100), far: .init(-2, -2, -90), nearArm: .init(35, 20), farArm: .init(-60, -85), width: 0.045, prop: .post(-0.31)),
        MovePose(torso: 180, near: .init(-24, -24, -60), far: .init(-2, -2, -90), nearArm: .init(35, 20), farArm: .init(-60, -85), width: 0.045, prop: .post(-0.31)),
    ]

}
