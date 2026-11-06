import SwiftUI

/// The Money Lens mark: a magnifying lens over a mango-yellow coin stamped
/// with a peso sign, with a coral glint on the glass.
///
/// Pure SwiftUI (no UIKit) so `Tools/render_app_icon.swift` can compile this
/// same file on macOS and render the app icon from it.
struct LensMark: View {
    enum Style {
        /// Navy lens and handle, for cream or white backgrounds.
        case onLight
        /// Cream lens and handle, for the navy app icon and hero card.
        case onDark
    }

    var style: Style = .onLight

    private static let navy = Color(red: 0x1B / 255, green: 0x2A / 255, blue: 0x4A / 255)
    private static let cream = Color(red: 0xFB / 255, green: 0xF7 / 255, blue: 0xEF / 255)
    private static let mango = Color(red: 0xF5 / 255, green: 0xB0 / 255, blue: 0x14 / 255)
    private static let coral = Color(red: 0xE8 / 255, green: 0x60 / 255, blue: 0x4C / 255)

    var body: some View {
        Canvas { context, size in
            let s = min(size.width, size.height)
            let frame = s
            let ring = style == .onLight ? Self.navy : Self.cream
            let center = CGPoint(x: frame * 0.43, y: frame * 0.43)
            let radius = frame * 0.31
            let ringWidth = frame * 0.075

            // Handle: a rounded bar leaving the lens at 45°.
            let angle = CGFloat.pi / 4
            let start = CGPoint(x: center.x + cos(angle) * (radius + ringWidth * 0.2),
                                y: center.y + sin(angle) * (radius + ringWidth * 0.2))
            let end = CGPoint(x: center.x + cos(angle) * (radius + frame * 0.27),
                              y: center.y + sin(angle) * (radius + frame * 0.27))
            var handle = Path()
            handle.move(to: start)
            handle.addLine(to: end)
            context.stroke(handle, with: .color(ring),
                           style: StrokeStyle(lineWidth: frame * 0.11, lineCap: .round))

            // Coin inside the glass.
            let coinRadius = radius - ringWidth * 0.5
            let coin = Path(ellipseIn: CGRect(x: center.x - coinRadius, y: center.y - coinRadius,
                                              width: coinRadius * 2, height: coinRadius * 2))
            context.fill(coin, with: .color(Self.mango))

            // Lens ring.
            let lens = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius,
                                              width: radius * 2, height: radius * 2))
            context.stroke(lens, with: .color(ring), lineWidth: ringWidth)

            // Glint on the glass, upper left.
            var glint = Path()
            glint.addArc(center: center, radius: coinRadius * 0.72,
                         startAngle: .degrees(200), endAngle: .degrees(245), clockwise: false)
            context.stroke(glint, with: .color(Self.coral),
                           style: StrokeStyle(lineWidth: frame * 0.035, lineCap: .round))

            // Peso sign.
            let peso = Text("₱")
                .font(.system(size: frame * 0.36, weight: .heavy, design: .rounded))
                .foregroundColor(Self.navy)
            context.draw(peso, at: CGPoint(x: center.x + frame * 0.012, y: center.y + frame * 0.005))
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityLabel("Money Lens")
    }
}

/// Square app-icon artwork: the mark on navy.
struct AppIconArtwork: View {
    var body: some View {
        ZStack {
            Color(red: 0x1B / 255, green: 0x2A / 255, blue: 0x4A / 255)
            LensMark(style: .onDark)
                .padding(.vertical, 120)
                .padding(.leading, 150)
                .padding(.trailing, 90)
        }
        .frame(width: 1024, height: 1024)
    }
}
