import AppKit
import CoreText
import SwiftUI

enum Typo {
    private static func p5(_ size: CGFloat, _ style: Font.TextStyle) -> Font {
        .custom("SiftNeo-P5M5", size: size, relativeTo: style)
    }

    static var largeTitle: Font { p5(36, .largeTitle) }
    static var title: Font { p5(30, .title) }
    static var title2: Font { p5(24, .title2) }
    static var title3: Font { p5(19, .title3) }
    static var headline: Font { p5(15, .headline) }
    static var body: Font { p5(14, .body) }
    static var subheadline: Font { p5(13, .subheadline) }
    static var footnote: Font { p5(12, .footnote) }
    static var caption: Font { p5(11, .caption) }
    static var caption2: Font { p5(10, .caption2) }
    static var label: Font { p5(10, .caption) }

    static func size(_ size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
        p5(size, style)
    }

    static func display(_ size: CGFloat) -> Font {
        .custom("SiftNeo-P5M5", fixedSize: size)
    }

    static func registerFont() {
        let url = Bundle.main.url(forResource: "SiftNeo-P5M5", withExtension: "ttf")
            ?? Bundle.main.url(forResource: "SiftNeo-P5M5", withExtension: "ttf", subdirectory: "Fonts")
        guard let url else { return }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }
}

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            let darkAppearance = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor(hex: darkAppearance ? dark : light)
        })
    }
}

extension NSColor {
    convenience init(hex: UInt32) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

enum Theme {
    static let accent = Color(light: 0xFF6600, dark: 0xFF6600)
    static let background = Color(light: 0xF5F5F7, dark: 0x000000)
    static let sidebar = Color(light: 0xEEEEF0, dark: 0x111111)
    static let card = Color(light: 0xFFFFFF, dark: 0x1C1C1E)
    static let cardRaised = Color(light: 0xFFFFFF, dark: 0x2C2C2E)
    static let ink = Color(light: 0x0A0A0A, dark: 0xFFFFFF)
    static let secondaryInk = Color(light: 0x626267, dark: 0xA1A1A6)
    static let tertiaryInk = Color(light: 0x77777C, dark: 0x8E8E93)
    static let separator = Color(light: 0xD9D9DE, dark: 0x38383A)
    static let fill = Color(light: 0xFF6600, dark: 0xFF6600).opacity(0.10)
    static let fillStrong = Color(light: 0xFF6600, dark: 0xFF6600).opacity(0.16)
    static let onAccent = Color(light: 0x0A0A0A, dark: 0x0A0A0A)
    static let corner: CGFloat = 22
    static let margin: CGFloat = 28
}

struct Card<Content: View>: View {
    var padding: CGFloat = 22
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                    .fill(Theme.card)
            )
    }
}

struct PageHeader: View {
    let title: String
    let subtitle: String
    var symbol: String?

    var body: some View {
        HStack(alignment: .center, spacing: 18) {
            if let symbol {
                Image(systemName: symbol)
                    .font(Typo.title2)
                    .foregroundStyle(Theme.accent)
                    .frame(width: 52, height: 52)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Theme.fill))
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(Typo.largeTitle)
                    .foregroundStyle(Theme.ink)
                Text(subtitle)
                    .font(Typo.subheadline)
                    .foregroundStyle(Theme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }
}

struct SectionHeader: View {
    let title: String
    var detail: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(Typo.title3).foregroundStyle(Theme.ink)
            Spacer()
            if let detail {
                Text(detail).font(Typo.footnote).monospacedDigit().foregroundStyle(Theme.secondaryInk)
            }
        }
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typo.headline)
            .foregroundStyle(isEnabled ? Theme.onAccent : Theme.secondaryInk)
            .padding(.horizontal, 20)
            .frame(minHeight: 42)
            .background {
                if #available(macOS 26.0, *) {
                    Capsule().fill(isEnabled ? Theme.accent : Color.gray.opacity(0.15)).glassEffect(
                        .regular.tint(isEnabled ? Theme.accent.opacity(0.9) : Color.gray.opacity(0.15)).interactive(),
                        in: .capsule
                    )
                } else {
                    Capsule().fill(isEnabled ? Theme.accent : Color.gray.opacity(0.15))
                }
            }
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typo.headline)
            .foregroundStyle(Theme.ink.opacity(isEnabled ? 1 : 0.35))
            .padding(.horizontal, 18)
            .frame(minHeight: 40)
            .background {
                if #available(macOS 26.0, *) {
                    Capsule().fill(.clear).glassEffect(.regular.interactive(), in: .capsule)
                } else {
                    Capsule().stroke(Theme.separator, lineWidth: 1)
                }
            }
    }
}

struct PressableStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.99 : 1)
            .opacity(configuration.isPressed ? 0.82 : 1)
            .animation(.snappy(duration: 0.16), value: configuration.isPressed)
    }
}

struct StorageRing: View {
    let fraction: Double
    let usedText: String
    let freeText: String
    var size: CGFloat = 172

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = 0.0

    var body: some View {
        ZStack {
            Circle().stroke(Theme.fill, lineWidth: 13)
            Circle()
                .trim(from: 0, to: max(0.001, min(shown, 1)))
                .stroke(Theme.accent, style: StrokeStyle(lineWidth: 13, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 4) {
                Text(usedText)
                    .font(Typo.display(25))
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                    .minimumScaleFactor(0.65)
                    .lineLimit(1)
                Text("belegt")
                    .font(Typo.caption)
                    .foregroundStyle(Theme.secondaryInk)
            }
            .padding(22)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Speicher")
        .accessibilityValue("\(usedText) belegt, \(freeText) frei")
        .onAppear { update(fraction) }
        .onChange(of: fraction) { _, value in update(value) }
    }

    private func update(_ value: Double) {
        if reduceMotion { shown = value } else {
            withAnimation(.easeOut(duration: 0.7)) { shown = value }
        }
    }
}

struct Metric: View {
    let value: String
    let label: String
    var symbol: String?

    var body: some View {
        HStack(spacing: 12) {
            if let symbol {
                Image(systemName: symbol)
                    .font(Typo.title3)
                    .foregroundStyle(Theme.accent)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Theme.fill))
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(value)
                    .font(Typo.title3)
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                    .contentTransition(.numericText())
                Text(label)
                    .font(Typo.caption)
                    .foregroundStyle(Theme.secondaryInk)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ToolRow: View {
    let symbol: String
    let title: String
    let detail: String
    var value: String?

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(Typo.headline)
                .foregroundStyle(Theme.accent)
                .frame(width: 38, height: 38)
                .background(Circle().fill(Theme.fill))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(Typo.body).foregroundStyle(Theme.ink)
                Text(detail).font(Typo.caption).foregroundStyle(Theme.secondaryInk).lineLimit(2)
            }
            Spacer(minLength: 12)
            if let value {
                Text(value).font(Typo.footnote).monospacedDigit().foregroundStyle(Theme.secondaryInk)
            }
            Image(systemName: "chevron.right").font(Typo.caption).foregroundStyle(Theme.tertiaryInk)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .contentShape(Rectangle())
    }
}

struct EmptyState: View {
    let symbol: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: symbol)
                .font(Typo.title)
                .foregroundStyle(Theme.secondaryInk)
                .frame(width: 64, height: 64)
                .background(Circle().fill(Theme.fill))
            Text(title).font(Typo.title3).foregroundStyle(Theme.ink)
            Text(message)
                .font(Typo.subheadline)
                .foregroundStyle(Theme.secondaryInk)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 440)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(36)
        .frame(maxWidth: .infinity)
    }
}

struct InlineMessage: View {
    let text: String
    var symbol = "info.circle"

    var body: some View {
        Label(text, systemImage: symbol)
            .font(Typo.caption)
            .foregroundStyle(Theme.secondaryInk)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct MAByline: View {
    var body: some View {
        VStack(spacing: 7) {
            Image("MAWordmark")
                .resizable()
                .renderingMode(.template)
                .aspectRatio(contentMode: .fit)
                .frame(height: 22)
                .foregroundStyle(Theme.accent)
            Text("Shady Nathan Tawfik · Bielefeld, DE")
                .font(Typo.caption)
                .foregroundStyle(Theme.tertiaryInk)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("ModernAmusement. Shady Nathan Tawfik, Bielefeld.")
    }
}

extension View {
    func pagePadding() -> some View {
        padding(.horizontal, Theme.margin).padding(.top, 26).padding(.bottom, 38)
    }
}
