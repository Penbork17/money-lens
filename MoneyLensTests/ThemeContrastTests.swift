import SwiftUI
import XCTest
@testable import MoneyLens

private enum ThemeTone {
    case ink, secondary, accent, mint, base, surface, danger
}

private extension Theme.color {
    static func tone(_ tone: ThemeTone) -> Color {
        switch tone {
        case .ink: ink
        case .secondary: secondary
        case .accent: accent
        case .mint: mint
        case .base: base
        case .surface: surface
        case .danger: danger
        }
    }
}

final class ThemeContrastTests: XCTestCase {
    private func ratio(_ lhs: ThemeTone, _ rhs: ThemeTone) -> Double {
        Theme.wcagContrastRatio(Theme.color.tone(lhs), Theme.color.tone(rhs))
    }

    func testAllTextOnBaseClearsFourPointFive() {
        XCTAssertGreaterThanOrEqual(ratio(.ink, .base), 4.5)
        XCTAssertGreaterThanOrEqual(ratio(.secondary, .base), 4.5)
    }

    func testButtonTextOnInkClearsFourPointFive() {
        XCTAssertGreaterThanOrEqual(ratio(.base, .ink), 4.5)
    }

    func testDangerClearsFourPointFiveOnBaseAndSurface() {
        XCTAssertGreaterThanOrEqual(ratio(.danger, .base), 4.5)
        XCTAssertGreaterThanOrEqual(ratio(.danger, .surface), 4.5)
    }

    func testAccentIsNonTextChromeOnly() {
        // Accent is reserved for indicators (selection dots, strokes) where 3:1 suffices.
        XCTAssertLessThan(ratio(.accent, .base), 4.5)
        XCTAssertGreaterThanOrEqual(ratio(.accent, .base), 3.0)
    }
}