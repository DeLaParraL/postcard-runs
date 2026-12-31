import RunnerKit
import SwiftUI

/// Card stock with visible fibers.
struct Paper: View {
    var color = Theme.paper
    var body: some View { color.overlay { Image("paper-grain").resizable(resizingMode: .tile) }.accessibilityHidden(true) }
}

extension View {
    /// Puts content on a piece of card. Everything inside switches to the inks that can be read on paper.
    func onPaper(_ color: Color = Theme.paper, corner: CGFloat = 4) -> some View {
        foregroundStyle(Theme.text)
            .background { Paper(color: color).clipShape(.rect(cornerRadius: corner)) }
            .environment(\.colorScheme, .light)
            .tint(Theme.teal)
    }

    /// The white edge of a printed postcard.
    func postcardEdge(_ width: CGFloat = 6) -> some View { padding(width).background { Paper() }.clipShape(.rect(cornerRadius: 3)) }
}

/// The round date mark a post office prints, with waves that cancel a stamp beside it.
struct Postmark: View {
    let day: Day
    var hasWaves = false

    var body: some View {
        ZStack {
            Circle().strokeBorder(lineWidth: 1.8)
            Circle().inset(by: 7).strokeBorder(lineWidth: 1.2)
            Text(day.shortText.uppercased()).font(.custom("BarlowCondensed-Bold", fixedSize: 13)).lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 10)
        }
        .frame(width: 58, height: 58)
        .overlay(alignment: .leading) {
            if hasWaves { Waves().stroke(lineWidth: 1.8).frame(width: 66, height: 36).offset(x: 56) }
        }
        .foregroundStyle(Theme.hex(0x4a1f66).opacity(0.82))
        .rotationEffect(.degrees(-10))
        .accessibilityHidden(true)
    }

    private struct Waves: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            for line in 0..<4 {
                let y = rect.minY + rect.height * (Double(line) + 0.5) / 4
                path.move(to: CGPoint(x: rect.minX, y: y))
                for x in stride(from: 0.0, through: rect.width, by: 2) { path.addLine(to: CGPoint(x: rect.minX + x, y: y + sin(x / rect.width * 6 * .pi) * 3)) }
            }
            return path
        }
    }
}

/// The corner of a postcard: a place for today's stamp, or the stamp once it is earned.
struct StampPlace: View {
    let stamp: Stamp?
    let day: Day

    var body: some View {
        if let stamp {
            StampFace(stamp: stamp).frame(width: 84)
                .shadow(color: .black.opacity(0.28), radius: 1.5, y: 1)
                .rotationEffect(.degrees(2))
                .overlay(alignment: .bottomLeading) { Postmark(day: day, hasWaves: true).scaleEffect(0.7).offset(x: -30, y: 22) }
        } else {
            Text("Today's stamp goes here").font(.custom("BarlowCondensed-Bold", fixedSize: 14)).multilineTextAlignment(.center).foregroundStyle(Theme.textSoft)
                .padding(8)
                .frame(width: 78, height: 92)
                .overlay { Rectangle().strokeBorder(Theme.dash, style: StrokeStyle(lineWidth: 1.6, dash: [4, 3])) }
        }
    }
}

/// A strip with a stub to tear off, for anything that opens a page.
struct TicketShape: Shape {
    var stub: CGFloat = 46
    func path(in rect: CGRect) -> Path {
        var notches = Path()
        for y in [rect.minY, rect.maxY] { notches.addEllipse(in: CGRect(x: rect.maxX - stub - 6, y: y - 6, width: 12, height: 12)) }
        return Path(roundedRect: rect, cornerRadius: 4).subtracting(notches)
    }
}
