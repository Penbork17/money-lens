import XCTest
@testable import MoneyLens

final class MoneyTests: XCTestCase {
    func testParsesPesoSignWithThousands() {
        XCTAssertEqual(Money.parse("₱1,234.50", currency: "PHP"), Decimal(string: "1234.50"))
    }

    func testParsesTrailingP() {
        XCTAssertEqual(Money.parse("P 89.75", currency: "PHP"), Decimal(string: "89.75"))
    }

    func testParsesPhpPrefix() {
        XCTAssertEqual(Money.parse("PHP 45", currency: "PHP"), Decimal(45))
    }

    func testReturnsNilForNoNumber() {
        XCTAssertNil(Money.parse("TOTAL", currency: "PHP"))
    }

    func testFormatsPeso() {
        XCTAssertTrue(Money.format(Decimal(string: "1234.5")!, currencyCode: "PHP").contains("1,234.50"))
    }
}
