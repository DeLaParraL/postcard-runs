import RunnerKit
import SwiftUI

/// The one main thing to do on a screen.
struct MainButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(Theme.action, in: .capsule)
            .shadow(color: Theme.pink.opacity(0.35), radius: 16, y: 8)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

/// A clear second choice beside the main one.
struct SecondButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Theme.teal)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Theme.night.opacity(0.5), in: .capsule)
            .overlay { Capsule().strokeBorder(Theme.teal, lineWidth: 1.5) }
            .contentShape(.capsule)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// A smaller choice inside a panel or below the main buttons. The filled shape is what says "tap me".
struct PillButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.bold())
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 18).padding(.vertical, 8)
            .frame(minHeight: 44)
            .background(.white.opacity(configuration.isPressed ? 0.28 : 0.16), in: .capsule)
            .overlay { Capsule().strokeBorder(.white.opacity(0.28)) }
            .contentShape(.capsule)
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

/// Text that opens a page, in a bubble with an arrow.
struct TapRow: View {
    var symbol: String?
    var tint: Color = Theme.gold
    let text: String
    let link: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if let symbol { Image(systemName: symbol).foregroundStyle(tint).accessibilityHidden(true) }
                VStack(alignment: .leading, spacing: 3) {
                    Text(text).foregroundStyle(.white)
                    Text(link).font(.subheadline.bold()).foregroundStyle(Theme.teal)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.subheadline.bold()).foregroundStyle(Theme.teal).accessibilityHidden(true)
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(Color(red: 0.227, green: 0.11, blue: 0.384).opacity(0.78), in: .rect(cornerRadius: 20))
            .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(.white.opacity(0.18)) }
            .contentShape(.rect(cornerRadius: 20))
        }
        .buttonStyle(.plain)
    }
}

extension ButtonStyle where Self == SecondButtonStyle {
    static var second: SecondButtonStyle { SecondButtonStyle() }
}

extension ButtonStyle where Self == MainButtonStyle {
    static var main: MainButtonStyle { MainButtonStyle() }
}

/// A translucent panel.
struct Panel<Content: View>: View {
    var spacing: CGFloat = 8
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(Color(red: 0.227, green: 0.11, blue: 0.384).opacity(0.78), in: .rect(cornerRadius: 22))
            .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(.white.opacity(0.14)) }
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
                if let symbol {
                    Image(systemName: symbol)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 46, height: 46)
                        .background(tint, in: .rect(cornerRadius: 15))
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline).foregroundStyle(.white)
                    if let detail { Text(detail).font(.subheadline).foregroundStyle(Theme.textSoft) }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 60)
            .background(Color(red: 0.227, green: 0.11, blue: 0.384).opacity(0.85), in: .rect(cornerRadius: 22))
            .overlay {
                RoundedRectangle(cornerRadius: 22).strokeBorder(isSelected ? Theme.teal : .white.opacity(0.14), lineWidth: isSelected ? 2 : 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A scene behind the top of a screen that fades into the night color.
struct SceneBackground: View {
    let name: String
    /// How strongly to darken the scene behind text, from 0 to 1.
    var dimming = 0.0
    var body: some View {
        VStack(spacing: 0) {
            Image(name).resizable().scaledToFit().frame(maxWidth: .infinity)
                .overlay(alignment: .bottom) {
                    LinearGradient(colors: [Theme.night.opacity(0), Theme.night.opacity(0.92), Theme.night], startPoint: .top, endPoint: .bottom)
                        .containerRelativeFrame(.vertical) { height, _ in height * 0.32 }
                }
            Spacer(minLength: 0)
        }
        .overlay {
            LinearGradient(stops: [.init(color: Theme.night.opacity(0), location: 0.04), .init(color: Theme.night, location: 0.36)], startPoint: .top, endPoint: .bottom)
                .opacity(dimming)
        }
        .background(Theme.night)
        .ignoresSafeArea()
        .accessibilityHidden(true)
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
            .foregroundStyle(.white)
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
            .background(Theme.gold, in: .capsule)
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
            .clipShape(.rect(cornerRadius: 16))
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

    /// A scrolling tab page on the shared background.
    func pageBackground() -> some View {
        background { Theme.background.ignoresSafeArea() }
    }
}
