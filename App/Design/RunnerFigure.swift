import RunnerKit
import SwiftUI

/// The app's runner: teal headband, pink shoes. The same drawing is used in the opening, the stretches and the strength moves.
/// Tools/scenes.js draws the same runner on the postcards, so change both together.
struct RunnerFigure {
    /// Joints in the runner's own space: 1 is about the runner's height, and y points up.
    struct Joints {
        var hip, chest, head: CGPoint
        /// Hip, knee, ankle, toe.
        var nearLeg, farLeg: [CGPoint]
        /// Shoulder, elbow, hand.
        var nearArm, farArm: [CGPoint]
        /// True when the runner faces the person looking at the picture.
        var facesUs = false
    }

    private static let skin = Color(red: 0.541, green: 0.290, blue: 0.204), farSkin = Color(red: 0.420, green: 0.208, blue: 0.157)
    private static let hair = Color(red: 0.141, green: 0.063, blue: 0.235), top = Color(red: 1, green: 0.710, blue: 0.239)
    private static let shorts = Color(red: 0.290, green: 0.122, blue: 0.525), farShorts = Color(red: 0.216, green: 0.078, blue: 0.400)
    private static let shoe = Color(red: 1, green: 0.247, blue: 0.557), farShoe = Color(red: 0.769, green: 0.149, blue: 0.420)
    private static let band = Color(red: 0.247, green: 0.839, blue: 0.769), sock = Color(red: 1, green: 0.957, blue: 0.863)

    let context: GraphicsContext
    let joints: Joints
    /// The runner's height on the picture.
    let height: Double
    /// Moves the headband's tails, for the opening.
    var flutter = 0.0
    /// Turns a joint into a point on the picture.
    let place: (CGPoint) -> CGPoint

    func draw() {
        arm(joints.farArm, joints.facesUs ? Self.skin : Self.farSkin)
        leg(joints.farLeg, joints.facesUs ? Self.skin : Self.farSkin, joints.facesUs ? Self.shorts : Self.farShorts, Self.farShoe)
        leg(joints.nearLeg, Self.skin, Self.shorts, Self.shoe)
        let hip = joints.hip, chest = joints.chest
        limb(chest, joints.head, 0.03, 0.03, Self.skin)
        limb(hip, mix(hip, chest, 0.2), 0.064, 0.062, Self.shorts)
        limb(mix(hip, chest, 0.28), mix(hip, chest, 0.92), 0.058, 0.07, Self.top)
        head()
        arm(joints.nearArm, Self.skin)
    }

    private func leg(_ leg: [CGPoint], _ skin: Color, _ shorts: Color, _ shoe: Color) {
        let calf = mix(leg[1], leg[2], 0.35)
        limb(leg[1], calf, 0.036, 0.039, skin)
        limb(calf, leg[2], 0.039, 0.021, skin)
        limb(leg[0], leg[1], 0.058, 0.037, skin)
        limb(mix(leg[2], leg[1], 0.1), leg[2], 0.024, 0.026, Self.sock)
        limb(mix(leg[2], leg[3], -0.3), leg[3], 0.027, 0.021, shoe)
        limb(leg[2], mix(leg[2], leg[3], 0.6), 0.029, 0.024, shoe)
        limb(leg[0], mix(leg[0], leg[1], 0.55), 0.066, 0.062, shorts)
    }

    private func arm(_ arm: [CGPoint], _ skin: Color) {
        limb(arm[0], arm[1], 0.033, 0.026, skin)
        limb(arm[1], arm[2], 0.026, 0.019, skin)
        dot(arm[2], 0.026, skin)
    }

    private func head() {
        // The head has its own directions: up from the chest, and forward to where the face points.
        let center = joints.head, dx = center.x - joints.chest.x, dy = center.y - joints.chest.y, length = max(hypot(dx, dy), 0.001)
        let up = CGPoint(x: dx / length, y: dy / length), forward = CGPoint(x: up.y, y: -up.x)
        func spot(_ f: Double, _ v: Double) -> CGPoint { CGPoint(x: center.x + forward.x * f + up.x * v, y: center.y + forward.y * f + up.y * v) }
        if joints.facesUs {
            for (f, v, r) in [(-0.05, 0.03, 0.036), (0.05, 0.03, 0.036), (-0.036, 0.066, 0.038), (0.036, 0.066, 0.038), (0, 0.08, 0.042)] { dot(spot(f, v), r, Self.hair) }
            limb(spot(0, 0), spot(0, -0.03), 0.06, 0.05, Self.skin)
            strip([spot(-0.058, 0.03), spot(0.058, 0.03)], 0.026)
            return
        }
        limb(spot(0, -0.01), spot(0.014, -0.03), 0.062, 0.046, Self.skin)
        dot(spot(0.064, -0.012), 0.013, Self.skin)
        for (f, v, r) in [(0.03, 0.066, 0.034), (-0.008, 0.08, 0.042), (-0.048, 0.058, 0.042), (-0.066, 0.02, 0.034), (-0.056, -0.016, 0.024)] { dot(spot(f, v), r, Self.hair) }
        let knot = spot(-0.082, 0.008)
        strip([spot(0.06, 0.03), knot], 0.026)
        for (index, (drop, bend)) in [(-0.02, 0.03), (0.02, 0.045)].enumerated() {
            let wave = sin(flutter + Double(index) * 1.3) * 0.022
            var tail = Path()
            tail.move(to: place(knot))
            let start = place(knot), end = place(spot(-0.2, drop + wave))
            if end.y < start.y - 0.08 * height {
                // Face down, the tails lie along the back instead of standing up.
                let back: Double = place(joints.hip).x < start.x ? -1 : 1, spread = Double(index) * 0.03
                tail.addQuadCurve(to: CGPoint(x: start.x + back * 0.13 * height, y: start.y + (spread - 0.01) * height), control: CGPoint(x: start.x + back * 0.06 * height, y: start.y - 0.035 * height))
            } else {
                tail.addQuadCurve(to: end, control: place(spot(-0.13, 0.02 + bend - wave)))
            }
            context.stroke(tail, with: .color(Self.band), style: StrokeStyle(lineWidth: 0.02 * height, lineCap: .round))
        }
    }

    private func strip(_ points: [CGPoint], _ width: Double) {
        var path = Path()
        path.addLines(points.map(place))
        context.stroke(path, with: .color(Self.band), style: StrokeStyle(lineWidth: width * height, lineCap: .round))
    }

    private func dot(_ center: CGPoint, _ radius: Double, _ color: Color) {
        let point = place(center), r = radius * height
        context.fill(Path(ellipseIn: CGRect(x: point.x - r, y: point.y - r, width: r * 2, height: r * 2)), with: .color(color))
    }

    private func mix(_ a: CGPoint, _ b: CGPoint, _ share: Double) -> CGPoint { CGPoint(x: a.x + (b.x - a.x) * share, y: a.y + (b.y - a.y) * share) }

    /// Two circles joined by their outer edges, which makes a rounded, tapered limb. The sizes are shares of the runner's height.
    private func limb(_ from: CGPoint, _ to: CGPoint, _ startShare: Double, _ endShare: Double, _ color: Color) {
        let a = place(from), b = place(to), start = startShare * height, end = endShare * height
        let distance = max(hypot(b.x - a.x, b.y - a.y), 0.001)
        let direction = atan2(b.y - a.y, b.x - a.x), lean = acos(min(max((start - end) / distance, -1), 1))
        var path = Path()
        path.addArc(center: a, radius: start, startAngle: .radians(direction + lean), endAngle: .radians(direction - lean + 2 * .pi), clockwise: false)
        path.addArc(center: b, radius: end, startAngle: .radians(direction - lean), endAngle: .radians(direction + lean), clockwise: false)
        path.closeSubpath()
        context.fill(path, with: .color(color))
    }
}

extension RunnerFigure.Joints {
    init(_ pose: MovePose) {
        func points(_ list: [MovePose.Point]) -> [CGPoint] { list.map { CGPoint(x: $0.x, y: $0.y) } }
        let joints = pose.joints, torso = points(joints.torso)
        self.init(hip: torso[0], chest: torso[1], head: CGPoint(x: joints.head.x, y: joints.head.y), nearLeg: points(joints.nearLeg), farLeg: points(joints.farLeg),
                  nearArm: points(joints.nearArm), farArm: points(joints.farArm), facesUs: pose.facesUs)
    }

    init(_ pose: RunnerPose) {
        func point(_ p: RunnerPose.Point) -> CGPoint { CGPoint(x: p.x, y: p.y) }
        func leg(_ leg: RunnerPose.Leg) -> [CGPoint] { [leg.hip, leg.knee, leg.ankle, leg.toe].map(point) }
        func arm(_ arm: RunnerPose.Arm) -> [CGPoint] { [arm.shoulder, arm.elbow, arm.hand].map(point) }
        self.init(hip: point(pose.hip), chest: point(pose.nearArm.shoulder), head: point(pose.head), nearLeg: leg(pose.nearLeg), farLeg: leg(pose.farLeg),
                  nearArm: arm(pose.nearArm), farArm: arm(pose.farArm))
    }
}
