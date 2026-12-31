import RunnerKit
import SwiftUI

/// Draws a run's shape as a glowing road under a neon sun. Each day gets its own colors, always the same ones.
struct RouteScene: View {
    let art: RouteArt
    let day: Day

    static let skies: [[Color]] = [
        [Color(red: 0.16, green: 0.05, blue: 0.36), Color(red: 0.78, green: 0.18, blue: 0.55), Color(red: 1, green: 0.56, blue: 0.36)],
        [Color(red: 0.05, green: 0.09, blue: 0.30), Color(red: 0.29, green: 0.20, blue: 0.62), Color(red: 0.95, green: 0.42, blue: 0.62)],
        [Color(red: 0.03, green: 0.16, blue: 0.30), Color(red: 0.05, green: 0.42, blue: 0.52), Color(red: 0.98, green: 0.72, blue: 0.48)],
        [Color(red: 0.10, green: 0.03, blue: 0.22), Color(red: 0.42, green: 0.10, blue: 0.50), Color(red: 0.30, green: 0.70, blue: 0.78)],
    ]

    var body: some View {
        Canvas { context, size in
            let sky = Self.skies[abs(day.number) % Self.skies.count], frame = CGRect(origin: .zero, size: size)
            context.fill(Path(frame), with: .linearGradient(.printed(sky, bands: 7), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))

            // The sun, cut by thin bands that widen toward the bottom.
            let sun = min(size.width, size.height) * 0.62, center = CGPoint(x: size.width / 2, y: size.height * 0.5)
            let disk = CGRect(x: center.x - sun / 2, y: center.y - sun / 2, width: sun, height: sun)
            context.drawLayer { layer in
                var bands = Path(frame)
                for band in 0..<5 {
                    let y = disk.midY + sun * (0.06 + 0.09 * Double(band))
                    bands.addRect(CGRect(x: disk.minX, y: y, width: sun, height: sun * (0.012 + 0.008 * Double(band))))
                }
                layer.clip(to: bands, style: FillStyle(eoFill: true))
                layer.opacity = 0.5
                layer.fill(Path(ellipseIn: disk), with: .linearGradient(.printed([Theme.sun, Theme.hex(0xff4f9a)], bands: 5), startPoint: CGPoint(x: 0, y: disk.minY), endPoint: CGPoint(x: 0, y: disk.maxY)))
            }
            // A few stars in fixed places.
            for star in 0..<26 {
                let x = Double((star * 73 + 19) % 100) / 100 * size.width, y = Double((star * 41 + 7) % 42) / 100 * size.height
                context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: star % 4 == 0 ? 2.4 : 1.4, height: star % 4 == 0 ? 2.4 : 1.4)), with: .color(.white.opacity(0.6)))
            }

            // The route keeps its own shape and never touches the edge.
            let space = min(size.width, size.height) * 0.76
            let origin = CGPoint(x: (size.width - space) / 2, y: (size.height - space) / 2)
            var road = Path()
            for (index, point) in art.points.enumerated() {
                let place = CGPoint(x: origin.x + point.x * space, y: origin.y + point.y * space)
                if index == 0 { road.move(to: place) } else { road.addLine(to: place) }
            }
            let width = max(space * 0.026, 2.5)
            func stroke(_ color: Color, _ scale: Double) {
                context.stroke(road, with: .color(color), style: StrokeStyle(lineWidth: width * scale, lineCap: .round, lineJoin: .round))
            }
            stroke(Theme.night.opacity(0.55), 3.4)
            stroke(Theme.leaf.opacity(0.35), 2.5)
            stroke(Theme.leaf, 1.3)
            stroke(.white, 0.5)
        }
        .accessibilityElement()
        .accessibilityLabel("The shape of a run, drawn as a glowing road under a neon sun")
        .accessibilityAddTraits(.isImage)
    }
}
