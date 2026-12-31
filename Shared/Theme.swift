import RunnerKit
import SwiftUI

enum Theme {
    static let night = Color(red: 0.082, green: 0.031, blue: 0.169)
    static let plum = Color(red: 0.208, green: 0.071, blue: 0.349)
    static let glow = Color(red: 0.478, green: 0.145, blue: 0.514)
    static let ink = Color(red: 0.102, green: 0.039, blue: 0.180)
    static let pink = Color(red: 1.0, green: 0.31, blue: 0.604)
    static let softPink = Color(red: 1.0, green: 0.56, blue: 0.74)
    static let orange = Color(red: 1.0, green: 0.56, blue: 0.29)
    static let gold = Color(red: 1.0, green: 0.816, blue: 0.541)
    static let teal = Color(red: 0.435, green: 0.941, blue: 0.886)
    static let lilac = Color(red: 0.718, green: 0.608, blue: 1.0)
    static let textSoft = Color(red: 0.89, green: 0.847, blue: 0.949)
    static let paper = Color(red: 1.0, green: 0.969, blue: 0.925)
    static let dash = Color(red: 0.647, green: 0.525, blue: 0.8)

    /// One color for each heart rate zone, from calm to hot. The number always appears with it.
    static func zone(_ number: Int) -> Color { [lilac, teal, gold, orange, pink][min(max(number, 1), 5) - 1] }

    static let action = LinearGradient(colors: [pink, orange], startPoint: .leading, endPoint: .trailing)
    static let background = RadialGradient(colors: [glow, plum, night], center: UnitPoint(x: 0.85, y: -0.08), startRadius: 0, endRadius: 620)
}

extension Font {
    /// Barlow Condensed for headlines. It grows with the runner's text size setting.
    static func headline(_ size: CGFloat, relativeTo style: Font.TextStyle = .largeTitle) -> Font {
        .custom("BarlowCondensed-Bold", size: size, relativeTo: style)
    }
}

/// One stamp: the day's own picture on paper, with a small badge for how it was earned.
struct StampFace: View {
    let stamp: Stamp

    private static let colors: [[(UInt32, UInt32)]] = [
        [(0x12307a, 0x7ad0ff), (0x2a1470, 0xc58bff), (0x0f4f7a, 0xa6f0e6)],
        [(0xc2408f, 0xffd0dc), (0x1f8a78, 0xd6f5a0), (0x6a4bc0, 0xffc4e6)],
        [(0xe0457a, 0xffd27a), (0x0c6fae, 0x8ff0d8), (0xff6a5e, 0xffe9a0)],
        [(0x7a1f4a, 0xff9a5a), (0x3a1470, 0xff7a8a), (0x8a3a1a, 0xffcf6a)],
    ]
    private static func color(_ hex: UInt32) -> Color {
        Color(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }

    var body: some View {
        // Everything is drawn in units of a stamp 60 wide and 72 tall.
        Canvas { context, size in
            context.scaleBy(x: size.width / 60, y: size.width / 60)
            let picture = stamp.picture, isLarge = size.width >= 40
            paper(in: context)
            let window = CGRect(x: 7.5, y: 7.5, width: 45, height: 57)
            var inside = context
            inside.clip(to: Path(roundedRect: window, cornerRadius: 2))
            let pair = Self.colors[picture.season][picture.colors]
            inside.fill(Path(window), with: .linearGradient(Gradient(colors: [Self.color(pair.0), Self.color(pair.1)]), startPoint: CGPoint(x: 30, y: 7), endPoint: CGPoint(x: 30, y: 65)))
            backdrop(picture, in: inside)
            if isLarge {
                inside.fill(Path(window), with: .linearGradient(Gradient(colors: [.clear, .black.opacity(0.42)]), startPoint: CGPoint(x: 30, y: 47), endPoint: CGPoint(x: 30, y: 65)))
            }
            context.draw(Image(picture.art), in: isLarge ? CGRect(x: 13, y: 14, width: 34, height: 34) : CGRect(x: 10, y: 14, width: 40, height: 40))
            if isLarge {
                let text = context.resolve(Text(stamp.day.shortText.uppercased()).font(.custom("BarlowCondensed-Bold", fixedSize: 9)).foregroundStyle(.white))
                let wide = text.measure(in: CGSize(width: 200, height: 40)).width
                var label = context
                label.translateBy(x: 10.5, y: 57.5)
                label.scaleBy(x: min(1, 29 / max(wide, 1)), y: min(1, 29 / max(wide, 1)))
                label.draw(text, at: .zero, anchor: .leading)
            }
            badge(isLarge: isLarge, in: context)
        }
        .aspectRatio(5 / 6, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel("\(stamp.picture.name) stamp")
        .accessibilityAddTraits(.isImage)
    }

    private func paper(in context: GraphicsContext) {
        let sheet = Path(CGRect(x: 3, y: 3, width: 54, height: 66))
        context.drawLayer { layer in
            if stamp.isGold {
                layer.fill(sheet, with: .linearGradient(Gradient(colors: [Self.color(0xffe9a3), Self.color(0xf2b632), Self.color(0xffe08a), Self.color(0xd9921a)]), startPoint: .zero, endPoint: CGPoint(x: 60, y: 72)))
            } else {
                layer.fill(sheet, with: .color(Theme.paper))
            }
            // The holes along the edge.
            layer.blendMode = .destinationOut
            var holes = Path()
            for i in 0..<8 { for y in [3.0, 69] { holes.addEllipse(in: CGRect(x: 3 + 54 * (Double(i) + 0.5) / 8 - 1.7, y: y - 1.7, width: 3.4, height: 3.4)) } }
            for i in 0..<10 { for x in [3.0, 57] { holes.addEllipse(in: CGRect(x: x - 1.7, y: 3 + 66 * (Double(i) + 0.5) / 10 - 1.7, width: 3.4, height: 3.4)) } }
            layer.fill(holes, with: .color(.black))
        }
    }

    /// Holidays always get sun rays. Other days take turns.
    private func backdrop(_ picture: DayPicture, in context: GraphicsContext) {
        switch picture.isHoliday ? 0 : abs(stamp.day.number) % 4 {
        case 0:
            var rays = Path()
            for i in 0..<12 {
                let a = Double(i) * .pi / 6, b = a + .pi / 12
                rays.move(to: CGPoint(x: 30, y: 31))
                rays.addLine(to: CGPoint(x: 30 + 60 * cos(a), y: 31 + 60 * sin(a)))
                rays.addLine(to: CGPoint(x: 30 + 60 * cos(b), y: 31 + 60 * sin(b)))
                rays.closeSubpath()
            }
            context.fill(rays, with: .color(.white.opacity(picture.isHoliday ? 0.28 : 0.15)))
        case 1:
            for r in [34.0, 26, 18] { context.fill(Path(ellipseIn: CGRect(x: 30 - r, y: 31 - r, width: 2 * r, height: 2 * r)), with: .color(.white.opacity(0.1))) }
        case 2:
            context.fill(Path(ellipseIn: CGRect(x: -6, y: 46, width: 46, height: 34)), with: .color(.white.opacity(0.2)))
            context.fill(Path(ellipseIn: CGRect(x: 22, y: 42, width: 48, height: 40)), with: .color(.white.opacity(0.18)))
            context.fill(Path(ellipseIn: CGRect(x: 38, y: 11, width: 11, height: 11)), with: .color(.white.opacity(0.35)))
        default:
            for (i, spot) in [(13.0, 13.0), (46, 12), (17, 53), (48, 48), (11, 34), (50, 30), (30, 11)].enumerated() {
                let r = i % 2 == 0 ? 2.2 : 1.5
                context.fill(Path(ellipseIn: CGRect(x: spot.0 - r, y: spot.1 - r, width: 2 * r, height: 2 * r)), with: .color(.white.opacity(0.32)))
            }
        }
    }

    private func badge(isLarge: Bool, in context: GraphicsContext) {
        let (icon, color): (String, UInt32) = switch stamp.source {
        case .run: ("figure.run", 0xe0357f)
        case .walk: ("figure.walk", 0x1f8f82)
        case .strength: ("dumbbell.fill", 0xc85a14)
        case .lesson: ("book.fill", 0x2f68c0)
        case .rest: ("moon.zzz.fill", 0x6a4bc0)
        }
        let r = isLarge ? 6.0 : 7, center = CGPoint(x: 47, y: 58)
        let circle = Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r))
        context.fill(circle, with: .color(Self.color(color)))
        context.stroke(circle, with: .color(Theme.paper), lineWidth: 1.2)
        guard isLarge else { return }
        var symbol = context.resolve(Image(systemName: icon))
        symbol.shading = .color(.white)
        let fit = 7.6 / max(symbol.size.width, symbol.size.height, 1)
        let size = CGSize(width: symbol.size.width * fit, height: symbol.size.height * fit)
        context.draw(symbol, in: CGRect(x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width, height: size.height))
    }
}

/// The five stamps toward a postcard.
struct StampRow: View {
    /// The stamps earned so far, up to five.
    let stamps: [Stamp]
    var width: CGFloat = 52
    var spacing: CGFloat = 10
    private var gold: Int { stamps.count { $0.isGold } }

    var body: some View {
        HStack(spacing: spacing) {
            ForEach(1...5, id: \.self) { number in
                Group {
                    if number <= stamps.count {
                        StampFace(stamp: stamps[number - 1])
                            .rotationEffect(.degrees([-3, 2, -2, 3, -2][number - 1]))
                    } else {
                        RoundedRectangle(cornerRadius: width * 0.12)
                            .strokeBorder(Theme.dash, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                    }
                }
                .aspectRatio(5 / 6, contentMode: .fit)
                .frame(maxWidth: width)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(stamps.count) of 5 stamps" + (gold == 0 ? "" : ", \(gold) with a gold edge"))
    }
}
