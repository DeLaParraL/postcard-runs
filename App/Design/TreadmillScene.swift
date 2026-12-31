import RunnerKit
import SwiftUI

/// The postcard for a treadmill run: a neon treadmill at a big window, with a city outside. Each day gets its own colors.
struct TreadmillScene: View {
    let day: Day

    var body: some View {
        Canvas { context, size in
            let sky = RouteScene.skies[abs(day.number) % RouteScene.skies.count], frame = CGRect(origin: .zero, size: size)
            context.fill(Path(frame), with: .linearGradient(Gradient(colors: sky), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))

            // Everything is placed in a 100 by 100 square, so it fits any shape of postcard.
            let unit = min(size.width, size.height) / 100, middle = size.width / 2, floor = size.height * 0.78
            func place(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: middle + (x - 50) * unit, y: floor + (y - 78) * unit) }

            let sun = CGRect(origin: place(28, 20), size: CGSize(width: 44 * unit, height: 44 * unit))
            context.drawLayer { layer in
                layer.opacity = 0.75
                layer.fill(Path(ellipseIn: sun), with: .linearGradient(Gradient(colors: [Theme.gold, Theme.pink]), startPoint: CGPoint(x: 0, y: sun.minY), endPoint: CGPoint(x: 0, y: sun.maxY)))
            }
            // The city, with a few lit windows.
            let step = 9 * unit
            for index in 0...Int(size.width / step) {
                let height = Double((index * 37 + 11) % 24 + 10) * unit, x = Double(index) * step
                context.fill(Path(CGRect(x: x, y: floor - height, width: step - unit, height: height)), with: .color(Theme.night.opacity(0.72)))
                for light in 0..<3 where (index + light) % 2 == 0 {
                    context.fill(Path(CGRect(x: x + 2 * unit, y: floor - height + Double(light * 4 + 3) * unit, width: 1.6 * unit, height: 1.8 * unit)), with: .color(Theme.gold.opacity(0.8)))
                }
            }
            // The window frame and the gym floor.
            for bar in [0.2, 0.8] { context.fill(Path(CGRect(x: size.width * bar - unit * 0.5, y: 0, width: unit, height: floor)), with: .color(Theme.night.opacity(0.5))) }
            context.fill(Path(CGRect(x: 0, y: floor, width: size.width, height: size.height - floor)), with: .color(Theme.night))

            func neon(_ path: Path, _ color: Color, _ width: Double) {
                for (scale, opacity) in [(2.6, 0.3), (1, 1)] {
                    context.stroke(path, with: .color(color.opacity(opacity)), style: StrokeStyle(lineWidth: width * scale * unit, lineCap: .round, lineJoin: .round))
                }
            }
            // The treadmill: a belt, an upright and a screen.
            neon(Path(roundedRect: CGRect(origin: place(20, 78), size: CGSize(width: 56 * unit, height: 7 * unit)), cornerRadius: 3.5 * unit), Theme.teal, 1.6)
            var upright = Path()
            upright.move(to: place(72, 78)); upright.addLine(to: place(79, 47)); upright.addLine(to: place(68, 50))
            neon(upright, Theme.teal, 1.6)
            var screen = Path()
            screen.move(to: place(79, 47)); screen.addLine(to: place(82, 38))
            neon(screen, Theme.gold, 2.2)

            // The runner, mid-stride.
            var runner = Path()
            runner.move(to: place(50, 40)); runner.addLine(to: place(46, 57))
            runner.move(to: place(46, 57)); runner.addLine(to: place(55, 63)); runner.addLine(to: place(53, 75)); runner.addLine(to: place(57, 75))
            runner.move(to: place(46, 57)); runner.addLine(to: place(41, 67)); runner.addLine(to: place(31, 66)); runner.addLine(to: place(30, 70))
            runner.move(to: place(49.5, 43)); runner.addLine(to: place(57, 50)); runner.addLine(to: place(63, 45))
            runner.move(to: place(49.5, 43)); runner.addLine(to: place(40, 48)); runner.addLine(to: place(37, 56))
            context.stroke(runner, with: .color(Theme.night.opacity(0.6)), style: StrokeStyle(lineWidth: 7 * unit, lineCap: .round, lineJoin: .round))
            context.stroke(runner, with: .color(.white), style: StrokeStyle(lineWidth: 4 * unit, lineCap: .round, lineJoin: .round))
            context.fill(Path(ellipseIn: CGRect(origin: place(48.5, 27), size: CGSize(width: 9 * unit, height: 9 * unit))), with: .color(.white))
        }
        .accessibilityElement()
        .accessibilityLabel("A runner on a neon treadmill, with a city at sunset outside the window")
        .accessibilityAddTraits(.isImage)
    }
}

/// The picture for a run: its route, or a treadmill when there was no route.
struct RunPicture: View {
    let art: RouteArt?
    let day: Day
    var body: some View { if let art { RouteScene(art: art, day: day) } else { TreadmillScene(day: day) } }
}

/// Outdoors or on a treadmill. The last choice stays until it is changed.
struct RunPlacePicker: View {
    let app: AppModel
    var body: some View {
        Picker("Where you're running", selection: Binding(get: { app.usesTreadmill }, set: { app.setUsesTreadmill($0) })) {
            Text("Outdoors").tag(false)
            Text("Treadmill").tag(true)
        }
        .pickerStyle(.segmented)
    }
}
