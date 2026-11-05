import SwiftUI
import UIKit

enum Theme {
    enum color {
        static let ink = Color(hex: "#464B71")
        static let accent = Color(hex: "#118AB2")
        static let mint = Color(hex: "#7CD5C7")
        static let base = Color(hex: "#F2F2ED")
        /// ink at 80% over base — the most faded text that still clears 4.5:1.
        static let secondary = Color(hex: "#686C89")
        /// Input-field / raised surface. Distinct from `base` so fields read as
        /// fields instead of blending into the screen.
        static let surface = Color.white
        /// Destructive/danger. Derived (spec §9) and checked ≥ 4.5:1 on `base`.
        static let danger = Color(hex: "#B00020")
    }
    
    static func space(_ multiplier: Int) -> CGFloat {
        switch multiplier {
        case 1:
            return 8
        case 2:
            return 16
        case 3:
            return 24
        case 4:
            return 32
        default:
            preconditionFailure("Theme.space only exposes 8/16/24/32 for multipliers 1-4")
        }
    }
    
    static let radius: CGFloat = 8

    /// WCAG contrast ratio between two opaque sRGB colors.
    static func wcagContrastRatio(_ lhs: Color, _ rhs: Color) -> Double {
        func luminance(_ color: Color) -> Double {
            let ui = UIColor(color)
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

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 1)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
