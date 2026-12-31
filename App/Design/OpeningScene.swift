import RunnerKit
import SwiftUI

/// The opening picture: someone running past palms at sunset. All of it is drawn in code, so it is sharp on every iPhone.
struct OpeningScene: View {
    let frame: OpeningTimeline.Frame
    /// Seconds of scenery that have gone by. The road passes fastest and the hills slowest, which gives depth.
    let scroll: Double

    private static let palm = Color(red: 0.208, green: 0.071, blue: 0.310)
    private static let farLimb = Color(red: 0.173, green: 0.067, blue: 0.278)
    private static let farShoe = Color(red: 0.761, green: 0.227, blue: 0.502)
    private static let sky = Gradient(stops: [
        .init(color: Color(red: 0.106, green: 0.059, blue: 0.302), location: 0),
        .init(color: Color(red: 0.353, green: 0.122, blue: 0.525), location: 0.35),
        .init(color: Color(red: 0.761, green: 0.184, blue: 0.553), location: 0.65),
        .init(color: Color(red: 1, green: 0.416, blue: 0.369), location: 0.88),
        .init(color: Color(red: 1, green: 0.753, blue: 0.443), location: 1),
    ])

    var body: some View {
        Canvas { context, size in
            // Starts as the plain color of Apple's launch screen, so there is no flash between the two.
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Theme.night))
            // Fades in as one picture. Fading each shape by itself would show the sun through the palms.
            context.opacity = frame.picture
            context.drawLayer { context in
                let ground = size.height * 0.69
                drawSky(context, size, ground)
                drawSun(context, size, ground)
                drawHills(context, size, ground)
                drawPalms(context, size, ground)
                drawRoad(context, size, ground)
                let height = size.height * 0.27
                Runner(context: context, pose: RunnerPose(stride: frame.stride), stride: frame.stride, height: height,
                       feet: CGPoint(x: size.width / 2 + frame.place * (size.width / 2 + height * 0.55), y: ground + size.height * 0.035)).draw()
            }
        }
    }

    private func drawSky(_ context: GraphicsContext, _ size: CGSize, _ ground: Double) {
        context.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: ground)),
                     with: .linearGradient(Self.sky, startPoint: .zero, endPoint: CGPoint(x: 0, y: ground)))
        // Stars in fixed places.
        for star in 0..<30 {
            let x = Double((star * 73 + 19) % 100) / 100 * size.width, y = Double((star * 41 + 7) % 42) / 100 * size.height * 0.8
            context.fill(Path(circle: CGPoint(x: x, y: y), radius: star % 4 == 0 ? 1.3 : 0.8), with: .color(.white.opacity(0.55)))
        }
    }

    private func drawSun(_ context: GraphicsContext, _ size: CGSize, _ ground: Double) {
        let radius = size.width * 0.36, center = CGPoint(x: size.width / 2, y: ground - radius * 0.78)
        let above = CGRect(x: 0, y: 0, width: size.width, height: ground)
        context.fill(Path(above), with: .radialGradient(Gradient(colors: [Theme.gold.opacity(0.45), Theme.gold.opacity(0)]),
                                                        center: center, startRadius: radius * 0.9, endRadius: radius * 1.6))
        context.drawLayer { layer in
            // Thin bands cut out of the sun, wider toward the bottom.
            var cut = Path(above)
            for band in 0..<5 {
                cut.addRect(CGRect(x: center.x - radius, y: center.y + radius * (0.12 + 0.16 * Double(band)),
                                   width: radius * 2, height: radius * (0.018 + 0.014 * Double(band))))
            }
            layer.clip(to: cut, style: FillStyle(eoFill: true))
            let colors = Gradient(stops: [.init(color: Color(red: 1, green: 0.941, blue: 0.753), location: 0),
                                          .init(color: Theme.gold, location: 0.55), .init(color: Theme.pink, location: 1)])
            layer.fill(Path(circle: center, radius: radius), with: .linearGradient(colors, startPoint: CGPoint(x: 0, y: center.y - radius),
                                                                                 endPoint: CGPoint(x: 0, y: center.y + radius)))
        }
    }

    private func drawHills(_ context: GraphicsContext, _ size: CGSize, _ ground: Double) {
        var hills = Path()
        hills.move(to: CGPoint(x: 0, y: ground))
        for x in stride(from: 0, through: size.width + 4, by: 4) {
            let along = (x + scroll * 18) / size.width
            hills.addLine(to: CGPoint(x: x, y: ground - size.height * (0.028 + 0.016 * sin(along * 7) + 0.010 * sin(along * 17 + 1))))
        }
        hills.addLine(to: CGPoint(x: size.width + 4, y: ground))
        context.fill(hills, with: .color(Color(red: 0.478, green: 0.165, blue: 0.557)))
    }

    private func drawPalms(_ context: GraphicsContext, _ size: CGSize, _ ground: Double) {
        let gap = size.width * 0.62, loop = gap * 4
        for index in 0..<4 {
            let start = Double(index) * gap + size.width * 0.12 - scroll * size.width * 0.42
            // A palm that leaves on the left comes back on the right.
            let x = (start.truncatingRemainder(dividingBy: loop) + loop).truncatingRemainder(dividingBy: loop) - gap * 0.6
            drawPalm(context, foot: CGPoint(x: x, y: ground + 2), height: size.height * (index % 2 == 0 ? 0.30 : 0.23), side: index % 2 == 0 ? 1 : -1)
        }
    }

    private func drawPalm(_ context: GraphicsContext, foot: CGPoint, height h: Double, side: Double) {
        let top = CGPoint(x: foot.x + side * h * 0.16, y: foot.y - h)
        var trunk = Path()
        trunk.move(to: CGPoint(x: foot.x - h * 0.022, y: foot.y))
        trunk.addQuadCurve(to: CGPoint(x: top.x - h * 0.01, y: top.y), control: CGPoint(x: foot.x - h * 0.01, y: foot.y - h * 0.6))
        trunk.addLine(to: CGPoint(x: top.x + h * 0.012, y: top.y))
        trunk.addQuadCurve(to: CGPoint(x: foot.x + h * 0.03, y: foot.y), control: CGPoint(x: foot.x + h * 0.03, y: foot.y - h * 0.6))
        context.fill(trunk, with: .color(Self.palm))
        for (angle, length) in [(-172.0, 0.36), (-148, 0.40), (-122, 0.30), (-90, 0.24), (-58, 0.30), (-32, 0.40), (-8, 0.36)] {
            let radians = angle * .pi / 180, reach = h * length
            let tip = CGPoint(x: top.x + cos(radians) * reach, y: top.y + sin(radians) * reach * 0.62 + reach * 0.36)
            let middle = CGPoint(x: top.x + cos(radians) * reach * 0.55, y: top.y + sin(radians) * reach * 0.62 - h * 0.02)
            var leaf = Path()
            leaf.move(to: top)
            leaf.addQuadCurve(to: tip, control: CGPoint(x: middle.x, y: middle.y - h * 0.05))
            leaf.addQuadCurve(to: CGPoint(x: top.x, y: top.y + h * 0.012), control: CGPoint(x: middle.x, y: middle.y + h * 0.045))
            context.fill(leaf, with: .color(Self.palm))
        }
    }

    private func drawRoad(_ context: GraphicsContext, _ size: CGSize, _ ground: Double) {
        let road = CGRect(x: 0, y: ground, width: size.width, height: size.height - ground)
        context.fill(Path(road), with: .linearGradient(Gradient(colors: [Self.palm, Theme.night]), startPoint: road.origin, endPoint: CGPoint(x: 0, y: size.height)))
        context.fill(Path(CGRect(x: 0, y: ground, width: size.width, height: 2)), with: .color(Theme.pink))
        let gap = size.width * 0.2, shift = (scroll * size.width * 1.1).truncatingRemainder(dividingBy: gap)
        for index in 0..<7 {
            let line = CGRect(x: Double(index) * gap - shift, y: ground + size.height * 0.085, width: gap * 0.55, height: 4)
            context.fill(Path(roundedRect: line, cornerRadius: 2), with: .color(Theme.gold.opacity(0.85)))
        }
    }

    /// Turns the joints of a `RunnerPose` into a silhouette. Every length is a share of the runner's height.
    private struct Runner {
        let context: GraphicsContext
        let pose: RunnerPose
        let stride: Double
        let height: Double
        let feet: CGPoint

        func draw() {
            // The shadow shrinks while both feet are in the air.
            let spread = height * (0.26 - (pose.hip.y - 0.489) * 1.6)
            context.fill(Path(ellipseIn: CGRect(x: feet.x - spread, y: feet.y + 2 - height * 0.022, width: spread * 2, height: height * 0.044)),
                         with: .color(Theme.night.opacity(0.55)))
            // From far to near, so the near arm and leg end up on top.
            arm(pose.farArm, OpeningScene.farLimb)
            leg(pose.farLeg, OpeningScene.farLimb, shoe: OpeningScene.farShoe)
            leg(pose.nearLeg, Theme.night, shoe: Theme.pink)
            limb(place(pose.hip), place(pose.chest), 0.062, 0.072, Theme.night)
            limb(place(pose.chest), place(pose.neck), 0.066, 0.030, Theme.night)
            limb(place(pose.neck), place(pose.head), 0.028, 0.030, Theme.night)
            head()
            arm(pose.nearArm, Theme.night)
        }

        private func place(_ point: RunnerPose.Point, _ dx: Double = 0, _ dy: Double = 0) -> CGPoint {
            CGPoint(x: feet.x + (point.x + dx) * height, y: feet.y - (point.y + dy) * height)
        }

        private func leg(_ leg: RunnerPose.Leg, _ color: Color, shoe: Color) {
            let hip = place(leg.hip), knee = place(leg.knee), ankle = place(leg.ankle), heel = place(leg.heel), toe = place(leg.toe)
            // The calf bulges a little behind the straight line from knee to ankle.
            let calf = CGPoint(x: knee.x + (ankle.x - knee.x) * 0.3 + (ankle.y - knee.y) * -0.045,
                               y: knee.y + (ankle.y - knee.y) * 0.3 + (ankle.x - knee.x) * 0.045)
            limb(hip, knee, 0.062, 0.041, color)
            limb(knee, calf, 0.041, 0.042, color)
            limb(calf, ankle, 0.042, 0.021, color)
            limb(heel, toe, 0.027, 0.019, shoe)
            limb(ankle, heel, 0.024, 0.027, shoe)
            limb(ankle, toe, 0.022, 0.017, shoe)
        }

        private func arm(_ arm: RunnerPose.Arm, _ color: Color) {
            limb(place(arm.shoulder), place(arm.elbow), 0.034, 0.026, color)
            limb(place(arm.elbow), place(arm.hand), 0.026, 0.018, color)
            limb(place(arm.hand), place(arm.hand, 0.012, 0.012), 0.024, 0.021, color)
        }

        private func head() {
            let head = pose.head, center = place(head)
            let skull = Path(ellipseIn: CGRect(x: -0.068 * height, y: -0.076 * height, width: 0.136 * height, height: 0.152 * height))
            context.fill(skull.applying(CGAffineTransform(translationX: center.x, y: center.y).rotated(by: 0.12)), with: .color(Theme.night))
            limb(place(head, 0.012, -0.030), place(head, 0.028, -0.048), 0.046, 0.032, Theme.night) // jaw
            limb(place(head, 0.050, -0.004), place(head, 0.070, -0.013), 0.018, 0.008, Theme.night) // nose
            // Hair bounces a moment after the body does.
            let beat = stride * 4 * .pi, bob = sin(beat - 1) * 0.007
            for (x, y, radius) in [(0.036, 0.070, 0.036), (-0.004, 0.086, 0.044), (-0.046, 0.066, 0.042), (-0.066, 0.028, 0.034), (-0.064, -0.010, 0.024)] {
                context.fill(Path(circle: place(head, x, y + bob), radius: radius * height), with: .color(Theme.night))
            }
            // A headband, with two tails that flutter behind.
            var band = Path()
            band.move(to: place(head, 0.062, 0.036))
            band.addLine(to: place(head, -0.088, 0.010))
            context.stroke(band, with: .color(Theme.teal), style: StrokeStyle(lineWidth: 0.024 * height, lineCap: .round))
            for tail in [0.0, 1.0] {
                let wave = sin(beat + tail * 1.3) * 0.022
                var ribbon = Path()
                ribbon.move(to: place(head, -0.088, 0.010))
                ribbon.addCurve(to: place(head, -0.243 + tail * 0.03, 0.020 + wave * 1.4 - tail * 0.045),
                                control1: place(head, -0.138, 0.040 + wave - tail * 0.02),
                                control2: place(head, -0.188, -0.010 - wave - tail * 0.03))
                context.stroke(ribbon, with: .color(Theme.teal), style: StrokeStyle(lineWidth: 0.017 * height, lineCap: .round))
            }
        }

        /// Two circles joined by their outer edges, which makes a rounded, tapered limb.
        private func limb(_ a: CGPoint, _ b: CGPoint, _ startShare: Double, _ endShare: Double, _ color: Color) {
            let start = startShare * height, end = endShare * height
            let distance = max(hypot(b.x - a.x, b.y - a.y), 0.001)
            let direction = atan2(b.y - a.y, b.x - a.x), lean = acos(min(max((start - end) / distance, -1), 1))
            var path = Path()
            path.addArc(center: a, radius: start, startAngle: .radians(direction + lean), endAngle: .radians(direction - lean + 2 * .pi), clockwise: false)
            path.addArc(center: b, radius: end, startAngle: .radians(direction - lean), endAngle: .radians(direction + lean), clockwise: false)
            path.closeSubpath()
            context.fill(path, with: .color(color))
        }
    }
}

private extension Path {
    init(circle center: CGPoint, radius: Double) {
        self.init(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }
}

#Preview { OpeningScene(frame: OpeningTimeline(reduceMotion: false).frame(at: 0.8), scroll: 0.8).ignoresSafeArea() }
