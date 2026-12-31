import RunnerKit
import SwiftUI
#if os(iOS)
import UIKit
#endif

/// The app's inks. Each one has a light version for the dark pages and a dark version for paper,
/// so the same name can be read on both. `Paper` switches everything inside it to the paper versions.
enum Theme {
    // The dark pages. Every tab has its own flat color.
    static let background = hex(0x3a1a66)
    static let progress = hex(0x0d4f4c)
    static let postcards = hex(0x6b1550)
    static let learn = hex(0x26307c)

    static let night = hex(0x150830)
    static let plum = hex(0x35125a)
    static let glow = hex(0x7a2583)
    static let ink = hex(0x2a0f3f)
    static let paper = hex(0xfff7e8)
    /// Fills that stay bright everywhere, for dark text to sit on.
    static let sun = hex(0xffc861)
    static let leaf = hex(0x3fd6c4)
    static let blush = hex(0xffb3c6)
    /// The main button.
    static let action = hex(0xff7a4d)

    // Inks for words, icons and charts.
    static let text = adaptive(0xfff7e8, paper: 0x2a0f3f)
    static let textSoft = adaptive(0xe6dcf0, paper: 0x5a4568)
    static let gold = adaptive(0xffd08a, paper: 0x9a4700)
    static let teal = adaptive(0x6ff0e2, paper: 0x0f6e63)
    static let pink = adaptive(0xff4f9a, paper: 0xd4246f)
    static let softPink = adaptive(0xff8fbd, paper: 0xb81e62)
    static let orange = adaptive(0xff8f4a, paper: 0xb84a12)
    static let lilac = adaptive(0xb79bff, paper: 0x5b3ba8)
    static let dash = adaptive(0xc3a9dd, paper: 0x8d7a9c)

    /// One color for each heart rate zone, from calm to hot. The number always appears with it.
    static func zone(_ number: Int) -> Color { [hex(0xb79bff), leaf, sun, hex(0xff8f4a), hex(0xff4f9a)][min(max(number, 1), 5) - 1] }

    static func hex(_ value: UInt32) -> Color {
        Color(red: Double(value >> 16 & 255) / 255, green: Double(value >> 8 & 255) / 255, blue: Double(value & 255) / 255)
    }

    private static func adaptive(_ page: UInt32, paper: UInt32) -> Color {
        #if os(iOS)
        let onPage = UIColor(hex(page)), onPaper = UIColor(hex(paper))
        return Color(uiColor: UIColor { $0.userInterfaceStyle == .light ? onPaper : onPage })
        #else
        return hex(page)
        #endif
    }
}

extension Gradient {
    /// Flat bands instead of a smooth blend, like the separate inks of a printed poster.
    static func printed(_ colors: [Color], bands: Int = 6) -> Gradient {
        Gradient(stops: (0..<bands).flatMap { band -> [Gradient.Stop] in
            let place = (Double(band) + 0.5) / Double(bands) * Double(colors.count - 1), index = min(Int(place), colors.count - 2)
            let color = colors[index].mix(with: colors[index + 1], by: place - Double(index))
            return [.init(color: color, location: Double(band) / Double(bands)), .init(color: color, location: Double(band + 1) / Double(bands))]
        })
    }
}

extension Font {
    /// Barlow Condensed for headlines. It grows with the runner's text size setting.
    static func headline(_ size: CGFloat, relativeTo style: Font.TextStyle = .largeTitle) -> Font {
        .custom("BarlowCondensed-Bold", size: size, relativeTo: style)
    }
    /// Yellowtail, the brush lettering of old travel postcards. Only for greetings on pictures.
    static func script(_ size: CGFloat) -> Font { .custom("Yellowtail-Regular", size: size, relativeTo: .largeTitle) }
}

/// One stamp: the day's own picture on paper, with a small badge for how it was earned.
struct StampFace: View {
    let stamp: Stamp

    /// The two inks each stamp is printed in: the background, then the picture. Three pairs for each season.
    private static let inks: [[(UInt32, UInt32)]] = [
        [(0x26307c, 0xffc861), (0x7fd3e0, 0x2a0f3f), (0x5b3ba8, 0xfff3dc)],
        [(0xd42e74, 0xfff3dc), (0xa9dfa0, 0x2a0f3f), (0x1f7f70, 0xfff3dc)],
        [(0xe8532a, 0xfff3dc), (0xffc861, 0x2a0f3f), (0x0f7f9e, 0xfff3dc)],
        [(0x8f2a4d, 0xffc861), (0xff9a45, 0x2a0f3f), (0x3a1a55, 0xff9a55)],
    ]

    var body: some View {
        // Everything is drawn in units of a stamp 60 wide and 72 tall.
        Canvas { context, size in
            context.scaleBy(x: size.width / 60, y: size.width / 60)
            let picture = stamp.picture, isLarge = size.width >= 40
            paper(in: context)
            let window = CGRect(x: 7.5, y: 7.5, width: 45, height: 57)
            var inside = context
            inside.clip(to: Path(roundedRect: window, cornerRadius: 2))
            let pair = Self.inks[picture.season][picture.colors], ink = Theme.hex(pair.1)
            inside.fill(Path(window), with: .color(Theme.hex(pair.0)))
            backdrop(picture, ink: ink, in: inside)
            var art = context.resolve(Image(picture.art).renderingMode(.template))
            art.shading = .color(ink)
            context.draw(art, in: isLarge ? CGRect(x: 12.5, y: 13, width: 35, height: 35) : CGRect(x: 10, y: 14, width: 40, height: 40))
            if isLarge {
                let text = context.resolve(Text(stamp.day.shortText.uppercased()).font(.custom("BarlowCondensed-Bold", fixedSize: 9)).foregroundStyle(ink))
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
                layer.fill(sheet, with: .color(Theme.hex(0xf2b632)))
            } else {
                layer.fill(sheet, with: .color(.white))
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
    private func backdrop(_ picture: DayPicture, ink: Color, in context: GraphicsContext) {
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
            context.fill(rays, with: .color(ink.opacity(picture.isHoliday ? 0.22 : 0.12)))
        case 1:
            for r in [34.0, 26, 18] { context.fill(Path(ellipseIn: CGRect(x: 30 - r, y: 31 - r, width: 2 * r, height: 2 * r)), with: .color(ink.opacity(0.1))) }
        case 2:
            context.fill(Path(ellipseIn: CGRect(x: -6, y: 46, width: 46, height: 34)), with: .color(ink.opacity(0.2)))
            context.fill(Path(ellipseIn: CGRect(x: 22, y: 42, width: 48, height: 40)), with: .color(ink.opacity(0.18)))
            context.fill(Path(ellipseIn: CGRect(x: 38, y: 11, width: 11, height: 11)), with: .color(ink.opacity(0.35)))
        default:
            for (i, spot) in [(13.0, 13.0), (46, 12), (17, 53), (48, 48), (11, 34), (50, 30), (30, 11)].enumerated() {
                let r = i % 2 == 0 ? 2.2 : 1.5
                context.fill(Path(ellipseIn: CGRect(x: spot.0 - r, y: spot.1 - r, width: 2 * r, height: 2 * r)), with: .color(ink.opacity(0.32)))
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
        context.fill(circle, with: .color(Theme.hex(color)))
        context.stroke(circle, with: .color(.white), lineWidth: 1.2)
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
