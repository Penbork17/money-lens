import XCTest
@testable import MoneyLens

/// WCAG checks for every text/background pairing the screens use, in both
/// light and dark mode.
final class ThemeContrastTests: XCTestCase {
    private typealias T = Theme.tone

    private func assertContrast(_ fg: Theme.Tone, on bg: Theme.Tone, atLeast minimum: Double,
                                _ label: String, file: StaticString = #filePath, line: UInt = #line) {
        for (mode, f, b) in [("light", fg.light, bg.light), ("dark", fg.dark, bg.dark)] {
            let ratio = Theme.wcagContrastRatio(f, b)
            XCTAssertGreaterThanOrEqual(ratio, minimum, "\(label) in \(mode): \(String(format: "%.2f", ratio))",
                                        file: file, line: line)
        }
    }

    func testBodyTextOnScreensAndCards() {
        for bg in [T.background, T.surface, T.surfaceAlt] {
            assertContrast(T.ink, on: bg, atLeast: 4.5, "ink")
            assertContrast(T.secondary, on: bg, atLeast: 4.5, "secondary")
        }
        assertContrast(T.ink, on: T.warningFill, atLeast: 4.5, "ink on warning")
    }

    func testButtonAndHeroText() {
        assertContrast(T.onPrimary, on: T.primary, atLeast: 4.5, "primary button label")
        assertContrast(T.onHero, on: T.hero, atLeast: 4.5, "hero amount")
        assertContrast(T.onHeroSecondary, on: T.hero, atLeast: 4.5, "hero caption")
    }

    func testStatusColorsAreReadable() {
        assertContrast(T.danger, on: T.surface, atLeast: 4.5, "danger text")
        assertContrast(T.warning, on: T.warningFill, atLeast: 3.0, "warning icon")
        assertContrast(T.accent, on: T.surface, atLeast: 3.0, "accent icon")
        assertContrast(T.primary, on: T.hero, atLeast: 3.0, "mango arrow on hero")
    }

    func testEveryCategoryColorIsVisibleOnCards() {
        for id in CategoryID.allCases {
            assertContrast(Theme.categoryTone(id), on: T.surface, atLeast: 3.0, "category \(id)")
        }
    }
}
