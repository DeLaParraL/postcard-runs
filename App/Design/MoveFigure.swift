import RunnerKit
import SwiftUI

/// Draws a move: one picture for a hold, or two side by side for a start and an end.
struct MoveFigure: View {
    let poses: [MovePose]
    var isSmall = false

    var body: some View {
        HStack(spacing: isSmall ? 0 : 8) {
            // A list only has room for the picture that shows the move best.
            ForEach(Array((isSmall ? Array(poses.suffix(1)) : poses).enumerated()), id: \.offset) { index, pose in
                VStack(spacing: 6) {
                    Canvas { context, size in Self.draw(pose, in: context, size: size) }
                        .aspectRatio(isSmall ? 1.1 : 1.02, contentMode: .fit)
                    if !isSmall, poses.count > 1 {
                        Text(index == 0 ? "Start" : "Then").font(.subheadline.bold()).foregroundStyle(Theme.textSoft)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }

    private static func draw(_ pose: MovePose, in context: GraphicsContext, size: CGSize) {
        let joints = pose.joints
        var left = joints.all.map(\.x).min()! - 0.05, right = joints.all.map(\.x).max()! + 0.05
        if case .wall(let x) = pose.prop { right = max(right, x + 0.05) }
        if case .chair(let x) = pose.prop { left = min(left, x - 0.2) }
        // Every picture has the same scale, so the start and the end can be compared.
        let scale = min(size.width / 1.2, size.height / 1.18), middle = (left + right) / 2, ground = size.height - 0.04 * scale
        func place(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: size.width / 2 + (x - middle) * scale, y: ground - y * scale) }
        func limb(_ points: [MovePose.Point], _ color: Color, _ width: Double) {
            var path = Path()
            path.addLines(points.map { place($0.x, $0.y) })
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width * scale, lineCap: .round, lineJoin: .round))
        }
        func block(_ from: Double, _ bottom: Double, _ to: Double, _ top: Double) {
            let a = place(from, top), b = place(to, bottom)
            context.fill(Path(roundedRect: CGRect(x: a.x, y: a.y, width: b.x - a.x, height: b.y - a.y), cornerRadius: 2), with: .color(Theme.dash.opacity(0.75)))
        }
        block(middle - 0.6, -0.012, middle + 0.6, 0)
        switch pose.prop {
        case .wall(let x): block(x, 0, x + 0.05, 1.1)
        case .post(let x): block(x - 0.012, 0, x + 0.012, 0.72)
        case .step(let x): block(x, 0, x + 0.4, MovePose.stepHeight)
        case .stepWithRail(let x):
            block(x, 0, x + 0.4, MovePose.stepHeight)
            block(x + 0.2, MovePose.stepHeight, x + 0.225, 0.85)
        case .chair(let x):
            block(x - 0.2, 0.2, x + 0.08, 0.23)
            block(x - 0.2, 0, x - 0.17, 0.51)
            block(x + 0.05, 0, x + 0.08, 0.23)
        case nil: break
        }
        // The far side is darker, so left and right are easy to tell apart.
        limb(joints.farArm, Color(red: 0.79, green: 0.54, blue: 0.36), 0.045)
        limb(joints.farLeg, Color(red: 0.7, green: 0.28, blue: 0.49), 0.062)
        limb(joints.torso, Theme.gold, 0.095)
        limb(joints.nearLeg, Theme.pink, 0.066)
        limb(joints.nearArm, Theme.orange, 0.05)
        let head = place(joints.head.x, joints.head.y), radius = 0.0625 * scale
        context.fill(Path(ellipseIn: CGRect(x: head.x - radius, y: head.y - radius, width: radius * 2, height: radius * 2)), with: .color(Theme.paper))
    }
}
