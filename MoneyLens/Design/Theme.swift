import SwiftUI
import UIKit

/// "Sari-sari Warm": deep navy ink, mango yellow and coral on warm cream —
/// the colours of a neighbourhood sari-sari store sign, kept calm enough for
/// a money app. Every token has a light and a dark value.
enum Theme {
    /// One colour token: its light- and dark-mode hex values.
    struct Tone {
        let light: String
        let dark: String

        var color: Color {
            Color(UIColor { traits in
                UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
            })
        }
    }

    enum tone {
        static let background = Tone(light: "#FBF7EF", dark: "#0F1626")
        static let surface = Tone(light: "#FFFFFF", dark: "#18223A")
        static let surfaceAlt = Tone(light: "#F3ECDD", dark: "#222E4A")
        static let ink = Tone(light: "#1B2A4A", dark: "#F6F1E7")
        static let secondary = Tone(light: "#5A6378", dark: "#A9B1C4")
        static let hairline = Tone(light: "#E7DFCF", dark: "#2A3654")
        /// Mango: primary buttons and highlights. Text on it uses `onPrimary`.
        static let primary = Tone(light: "#F5B014", dark: "#F7BE3B")
        static let onPrimary = Tone(light: "#1B2A4A", dark: "#1B2A4A")
        /// Coral: secondary accent for chrome and small highlights.
        static let accent = Tone(light: "#D9503B", dark: "#F07A66")
        static let success = Tone(light: "#1F7A52", dark: "#4CC08A")
        static let danger = Tone(light: "#B3261E", dark: "#FF8A80")
        static let warning = Tone(light: "#8A5A00", dark: "#F7BE3B")
        static let warningFill = Tone(light: "#FDF0D2", dark: "#3A3218")
        /// The dashboard's summary card: navy in light mode, lifted navy in dark.
        static let hero = Tone(light: "#1B2A4A", dark: "#22305A")
        static let onHero = Tone(light: "#FBF7EF", dark: "#F6F1E7")
        static let onHeroSecondary = Tone(light: "#C9CFDC", dark: "#B9C1D6")
        static let tabTint = Tone(light: "#1B2A4A", dark: "#F7BE3B")

        static let all: [(String, Tone)] = [
            ("background", background), ("surface", surface), ("surfaceAlt", surfaceAlt),
            ("ink", ink), ("secondary", secondary), ("hairline", hairline),
            ("primary", primary), ("onPrimary", onPrimary), ("accent", accent),
            ("success", success), ("danger", danger), ("warning", warning),
            ("warningFill", warningFill), ("hero", hero), ("onHero", onHero),
            ("onHeroSecondary", onHeroSecondary), ("tabTint", tabTint),
        ]
    }

    enum color {
        static let background = tone.background.color
        static let surface = tone.surface.color
        static let surfaceAlt = tone.surfaceAlt.color
        static let ink = tone.ink.color
        static let secondary = tone.secondary.color
        static let hairline = tone.hairline.color
        static let primary = tone.primary.color
        static let onPrimary = tone.onPrimary.color
        static let accent = tone.accent.color
        static let success = tone.success.color
        static let danger = tone.danger.color
        static let warning = tone.warning.color
        static let warningFill = tone.warningFill.color
        static let hero = tone.hero.color
        static let onHero = tone.onHero.color
        static let onHeroSecondary = tone.onHeroSecondary.color
        static let tabTint = tone.tabTint.color
    }

    /// Category hues, chosen to stay distinguishable side by side in the
    /// spending bar and to clear 3:1 against the card surface in both modes.
    static func categoryTone(_ id: CategoryID?) -> Tone {
        switch id {
        case .groceries: Tone(light: "#2E8B57", dark: "#5CC08A")
        case .produce: Tone(light: "#5E8C1F", dark: "#9BCB4E")
        case .dining: Tone(light: "#D9503B", dark: "#F07A66")
        case .transport: Tone(light: "#2F6FB3", dark: "#6FA8E8")
        case .bills: Tone(light: "#7C5CC4", dark: "#A98BF0")
        case .health: Tone(light: "#C0392B", dark: "#FF7F72")
        case .essentials: Tone(light: "#C2477F", dark: "#F07AB0")
        case .household: Tone(light: "#1C8A96", dark: "#4CC3CF")
        case .shopping: Tone(light: "#B5701E", dark: "#F0A24A")
        case .electronics: Tone(light: "#4A55C8", dark: "#8A93F2")
        case .hardware: Tone(light: "#7A5C3A", dark: "#C9A47A")
        case .furniture: Tone(light: "#A65A3A", dark: "#E39A78")
        case .school: Tone(light: "#9A7400", dark: "#E8C24A")
        case .pets: Tone(light: "#8C5A2B", dark: "#D9A06A")
        case .leisure: Tone(light: "#D0601E", dark: "#F59A5A")
        case .services: Tone(light: "#5F6B7D", dark: "#A3AFC2")
        case .other, .none: Tone(light: "#6B7280", dark: "#9CA3AF")
        }
    }

    static func categoryColor(_ category: Category?) -> Color {
        categoryTone(category?.builtInID).color
    }

    static func space(_ multiplier: Int) -> CGFloat {
        switch multiplier {
        case 1: 8
        case 2: 16
        case 3: 24
        case 4: 32
        case 5: 40
        case 6: 48
        default: preconditionFailure("Theme.space only exposes 8...48 for multipliers 1-6")
        }
    }

    static let radius: CGFloat = 12
    static let cardRadius: CGFloat = 20
    static let buttonHeight: CGFloat = 54

    /// WCAG contrast ratio between two opaque sRGB colors given as hex.
    static func wcagContrastRatio(_ lhs: String, _ rhs: String) -> Double {
        wcagContrastRatio(UIColor(hex: lhs), UIColor(hex: rhs))
    }

    static func wcagContrastRatio(_ lhs: UIColor, _ rhs: UIColor) -> Double {
        func luminance(_ ui: UIColor) -> Double {
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            ui.getRed(&r, green: &g, blue: &b, alpha: &a)
            func lin(_ c: CGFloat) -> Double {
                let c = Double(c)
                return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
        }
        let l1 = luminance(lhs)
        let l2 = luminance(rhs)
        return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
    }
}

// MARK: - Components

/// Subtle 200ms press feedback on every Button; honors reduced motion.
struct PressableButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .scaleEffect(reduceMotion ? 1 : (pressed ? 0.97 : 1))
            .opacity(reduceMotion ? 1 : (pressed ? 0.85 : 1))
            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: pressed)
    }
}

/// Full-width mango button: the one main action on a screen.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Jost.headline())
            .foregroundStyle(Theme.color.onPrimary)
            .frame(maxWidth: .infinity, minHeight: Theme.buttonHeight)
            .background(Theme.color.primary.opacity(isEnabled ? 1 : 0.45), in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Full-width quiet button on the card surface.
struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Jost.headline())
            .foregroundStyle(Theme.color.ink)
            .frame(maxWidth: .infinity, minHeight: Theme.buttonHeight)
            .background(Theme.color.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(Theme.color.hairline, lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Rounded surface card used across the app.
struct Card<Content: View>: View {
    var padding: CGFloat = Theme.space(2)
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.color.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
    }
}

/// A category's symbol in a soft tinted circle.
struct CategoryIcon: View {
    let category: Category?
    var size: CGFloat = 40

    var body: some View {
        let tint = Theme.categoryColor(category)
        Image(systemName: category?.symbol ?? "questionmark")
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(tint.opacity(0.16), in: Circle())
            .accessibilityHidden(true)
    }
}

/// Small rounded label showing a category with its colour.
struct CategoryChip: View {
    let category: Category?

    var body: some View {
        let tint = Theme.categoryColor(category)
        HStack(spacing: 6) {
            Image(systemName: category?.symbol ?? "questionmark")
                .font(.system(size: 12, weight: .semibold))
            Text(category?.name ?? "Choose category")
                .font(Jost.caption())
                .lineLimit(1)
        }
        .foregroundStyle(category == nil ? Theme.color.secondary : Theme.color.ink)
        .padding(.horizontal, 10)
        .frame(minHeight: 30)
        .background(tint.opacity(category == nil ? 0.08 : 0.16), in: Capsule())
    }
}

/// Section heading used above cards.
struct SectionTitle: View {
    let text: String
    var trailing: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(text)
                .font(Jost.headline())
                .foregroundStyle(Theme.color.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(Jost.caption())
                    .foregroundStyle(Theme.color.secondary)
            }
        }
        .padding(.horizontal, 4)
    }
}

/// Labelled input field on the card surface.
struct FieldRow<Field: View>: View {
    let label: String
    @ViewBuilder var field: Field

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(Jost.caption())
                .foregroundStyle(Theme.color.secondary)
            field
                .font(Jost.body())
                .foregroundStyle(Theme.color.ink)
                .padding(.horizontal, 14)
                .frame(minHeight: 48)
                .background(Theme.color.surfaceAlt, in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
        }
    }
}

extension View {
    /// Applies the warm background behind lists and scroll views.
    func themedBackground() -> some View {
        self
            .scrollContentBackground(.hidden)
            .background(Theme.color.background.ignoresSafeArea())
    }

    /// Solid backing behind the status bar for screens without a nav bar, so
    /// scrolled content doesn't run under the clock.
    func statusBarBacking() -> some View {
        safeAreaInset(edge: .top, spacing: 0) {
            Theme.color.background
                .frame(height: 0)
                .background(Theme.color.background.ignoresSafeArea(edges: .top))
        }
    }
}

// MARK: - Hex colours

extension UIColor {
    convenience init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default: (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(red: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: CGFloat(a) / 255)
    }
}

extension Color {
    init(hex: String) {
        self.init(UIColor(hex: hex))
    }
}
