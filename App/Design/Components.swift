import RunnerKit
import SwiftUI

/// The one main thing to do on a screen.
struct MainButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(Theme.action, in: .rect(cornerRadius: 14))
            .shadow(color: Theme.hex(0xff4f9a).opacity(0.35), radius: 14, y: 6)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

/// A clear second choice beside the main one.
struct SecondButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Theme.text)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 50)
            .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.text, lineWidth: 1.6) }
            .contentShape(.rect(cornerRadius: 14))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// A smaller choice inside a panel or below the main buttons. The filled shape is what says "tap me".
struct PillButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.bold())
            .foregroundStyle(Theme.text)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16).padding(.vertical, 8)
            .frame(minHeight: 44)
            .background(Theme.text.opacity(configuration.isPressed ? 0.24 : 0.1), in: .rect(cornerRadius: 10))
            .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.text.opacity(0.5), lineWidth: 1.2) }
            .contentShape(.rect(cornerRadius: 10))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}

extension ButtonStyle where Self == PillButtonStyle {
    static var pill: PillButtonStyle { PillButtonStyle() }
}

/// Two small choices side by side, or stacked when the text is large.
struct PillPair<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { content }
            VStack(alignment: .leading, spacing: 10) { content }
        }
        .buttonStyle(.pill)
    }
}

/// Text that opens a page, printed on a ticket with an arrow on its stub.
struct TapRow: View {
    var symbol: String?
    var tint: Color = Theme.gold
    let text: String
    let link: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 0) {
                HStack(spacing: 12) {
                    if let symbol { Image(systemName: symbol).foregroundStyle(tint).frame(width: 26).accessibilityHidden(true) }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(text)
                        Text(link).font(.subheadline.bold()).foregroundStyle(Theme.teal)
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14).padding(.vertical, 12)
                Image(systemName: "arrow.right").font(.headline).foregroundStyle(Theme.ink)
                    .frame(width: 46).frame(maxHeight: .infinity)
                    // The stub keeps the bright version of the color.
                    .background { tint.environment(\.colorScheme, .dark) }
                    .overlay(alignment: .leading) { Line().stroke(Theme.ink.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [3, 4])).frame(width: 1).padding(.vertical, 9) }
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: 60)
            .fixedSize(horizontal: false, vertical: true)
            .background(Theme.panel)
            .clipShape(TicketShape())
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path { Path { $0.move(to: CGPoint(x: rect.midX, y: rect.minY)); $0.addLine(to: CGPoint(x: rect.midX, y: rect.maxY)) } }
    }
}

extension ButtonStyle where Self == SecondButtonStyle {
    static var second: SecondButtonStyle { SecondButtonStyle() }
}

extension ButtonStyle where Self == MainButtonStyle {
    static var main: MainButtonStyle { MainButtonStyle() }
}

/// A place for words, in the purple of the evening sky.
struct Panel<Content: View>: View {
    var spacing: CGFloat = 8
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(Theme.panel.opacity(0.86), in: .rect(cornerRadius: 14))
            .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(.white.opacity(0.12)) }
    }
}

/// A choice in a list, such as a goal or an answer.
struct ChoiceButton: View {
    let title: String
    var detail: String?
    var symbol: String?
    var tint: Color = Theme.softPink
    var isSelected = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                if let symbol { Image(systemName: symbol).font(.title2).foregroundStyle(isSelected ? Theme.ink : tint).frame(width: 34).accessibilityHidden(true) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    if let detail { Text(detail).font(.subheadline).foregroundStyle(isSelected ? Theme.ink : Theme.textSoft) }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "arrow.right").font(.headline).accessibilityHidden(true)
            }
            .padding(.horizontal, 14).padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 60)
            .foregroundStyle(isSelected ? Theme.ink : Theme.text)
            .background(isSelected ? AnyShapeStyle(Theme.action) : AnyShapeStyle(Theme.panel), in: .rect(cornerRadius: 14))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct Headline: View {
    let text: String
    var size: CGFloat = 52
    init(_ text: String, size: CGFloat = 52) {
        self.text = text
        self.size = size
    }
    var body: some View {
        Text(text)
            .font(.headline(size))
            .foregroundStyle(Theme.text)
            .tightLines()
            .textRenderer(RoomForTails(space: size * 0.3))
            .padding(.bottom, size * 0.12)
            // Headlines start large, so they stop growing before one word fills the screen.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Tight lines would cut the tails off letters such as "y" and "g".
/// This draws the text as usual, with room to spill past its own edges.
struct RoomForTails: TextRenderer {
    let space: CGFloat
    var displayPadding: EdgeInsets { EdgeInsets(top: space, leading: 0, bottom: space, trailing: 0) }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        for line in layout { context.draw(line) }
    }
}

/// The strip on a race postcard. It is part of the picture, so it keeps one size.
struct PostcardBanner: View {
    let text: String
    var body: some View {
        Text(text).font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.ink)
            .lineLimit(1).minimumScaleFactor(0.6)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Theme.sun)
            .padding(8)
    }
}

struct PostcardImage: View {
    let art: String
    let description: String
    var height: CGFloat
    /// A race's distance and date, printed on the picture.
    var banner: String?

    init(art: String, description: String, height: CGFloat, banner: String? = nil) {
        (self.art, self.description, self.height, self.banner) = (art, description, height, banner)
    }
    init(card: Postcard, height: CGFloat) { self.init(art: card.art, description: card.artDescription, height: height, banner: card.banner) }

    var body: some View {
        // The clear shape sets the size, so a wide picture can't push the layout sideways.
        Color.clear
            .frame(maxWidth: .infinity).frame(height: height)
            .overlay { Image(art).resizable().scaledToFill() }
            .overlay(alignment: .bottomLeading) { if let banner { PostcardBanner(text: banner) } }
            .overlay { Image("paper-grain").resizable(resizingMode: .tile).opacity(0.5) }
            .clipShape(.rect(cornerRadius: 2))
            .accessibilityElement()
            .accessibilityLabel([description, banner].compactMap { $0 }.joined(separator: ". "))
            .accessibilityAddTraits(.isImage)
    }
}

extension View {
    /// Pulls headline lines together. Earlier versions of iOS keep the typeface's own spacing.
    @ViewBuilder func tightLines() -> some View {
        if #available(iOS 26, *) { lineHeight(.multiple(factor: 0.95)) } else { self }
    }

    /// A scrolling page with the sunset behind it.
    func pageBackground() -> some View {
        background { Theme.background.ignoresSafeArea() }
            // Cards scroll under the clock, so a strip of the same sky keeps the clock readable.
            .overlay {
                GeometryReader { page in
                    let top = page.safeAreaInsets.top
                    Rectangle().fill(Theme.background)
                        .frame(width: page.size.width, height: page.size.height + top + page.safeAreaInsets.bottom)
                        .mask(alignment: .top) { Rectangle().frame(height: top) }
                        .offset(y: -top)
                }
                .allowsHitTesting(false).accessibilityHidden(true)
            }
            .toolbarBackground(Theme.night, for: .tabBar)
            .toolbarBackgroundVisibility(.visible, for: .tabBar)
            .toolbarColorScheme(.dark, for: .tabBar)
    }
}
