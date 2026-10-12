import XCTest
@testable import MoneyLens

final class ThemeTests: XCTestCase {
    func testSpacingScaleIsEightPoint() {
        XCTAssertEqual(Theme.space(2), 16)
        XCTAssertEqual(Theme.space(1), 8)
    }
}
