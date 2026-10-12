import SwiftUI

enum Theme {
    enum color {
        static let ink = Color(hex: "#464B71")
        static let accent = Color(hex: "#118AB2")
        static let mint = Color(hex: "#7CD5C7")
        static let base = Color(hex: "#F2F2ED")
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
    
    static let radius: CGFloat = 10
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
