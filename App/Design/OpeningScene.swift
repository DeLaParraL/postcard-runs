import RunnerKit
import SwiftUI

/// The opening picture: someone running past palms at sunset. All of it is drawn in code, so it is sharp on every iPhone.
struct OpeningScene: View {
    let frame: OpeningTimeline.Frame
    /// Seconds of scenery that have gone by. The road passes fastest and the hills slowest, which gives depth.
    let scroll: Double

    private static let palm = Color(red: 0.208, green: 0.071, blue: 0.310)
    private static let sky = Gradient.printed([Color(red: 0.227, green: 0.102, blue: 0.471), Color(red: 0.541, green: 0.165, blue: 0.573), Color(red: 0.878, green: 0.208, blue: 0.498), Color(red: 1, green: 0.478, blue: 0.302)], bands: 7)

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
                let pose = RunnerPose(stride: frame.stride), feet = CGPoint(x: size.width / 2 + frame.place * (size.width / 2 + height * 0.55), y: ground + size.height * 0.035)
                // The shadow shrinks while both feet are in the air.
                let spread = height * (0.26 - (pose.hip.y - 0.489) * 1.6)
                context.fill(Path(ellipseIn: CGRect(x: feet.x - spread, y: feet.y + 2 - height * 0.022, width: spread * 2, height: height * 0.044)), with: .color(Theme.night.opacity(0.55)))
                RunnerFigure(context: context, joints: .init(pose), height: height, flutter: frame.stride * 4 * .pi) { CGPoint(x: feet.x + $0.x * height, y: feet.y - $0.y * height) }.draw()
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
        var ring = context
        ring.clip(to: Path(above))
        ring.fill(Path(circle: center, radius: radius * 1.24), with: .color(Color(red: 1, green: 0.604, blue: 0.333)))
        context.drawLayer { layer in
            // Thin bands cut out of the sun, wider toward the bottom.
            var cut = Path(above)
            for band in 0..<5 {
                cut.addRect(CGRect(x: center.x - radius, y: center.y + radius * (0.12 + 0.16 * Double(band)),
                                   width: radius * 2, height: radius * (0.018 + 0.014 * Double(band))))
            }
            layer.clip(to: cut, style: FillStyle(eoFill: true))
            layer.fill(Path(circle: center, radius: radius), with: .color(Theme.sun))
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
        context.fill(Path(road), with: .color(Theme.hex(0x220b3a)))
        context.fill(Path(CGRect(x: 0, y: ground, width: size.width, height: 2)), with: .color(Theme.pink))
        let gap = size.width * 0.2, shift = (scroll * size.width * 1.1).truncatingRemainder(dividingBy: gap)
        for index in 0..<7 {
            let line = CGRect(x: Double(index) * gap - shift, y: ground + size.height * 0.085, width: gap * 0.55, height: 4)
            context.fill(Path(roundedRect: line, cornerRadius: 2), with: .color(Theme.sun))
        }
    }

}

private extension Path {
    init(circle center: CGPoint, radius: Double) {
        self.init(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }
}

#Preview { OpeningScene(frame: OpeningTimeline(reduceMotion: false).frame(at: 0.8), scroll: 0.8).ignoresSafeArea() }
