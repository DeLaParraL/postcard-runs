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

/// The five stamps toward a postcard.
struct StampRow: View {
    /// The pictures of the stamps earned so far, up to five.
    let art: [String]
    var width: CGFloat = 52
    var spacing: CGFloat = 10
    private var gold: Int { art.count { $0.contains("gold") } }

    var body: some View {
        HStack(spacing: spacing) {
            ForEach(1...5, id: \.self) { number in
                Group {
                    if number <= art.count {
                        Image(art[number - 1]).resizable().scaledToFit()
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
        .accessibilityLabel("\(art.count) of 5 stamps" + (gold == 0 ? "" : ", \(gold) with a gold edge"))
    }
}
