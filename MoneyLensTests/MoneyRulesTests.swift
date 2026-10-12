import XCTest
@testable import MoneyLens

final class MoneyRulesTests: XCTestCase {
    func testLineSumMultipliesUnitPriceByQuantity() {
        let receipt = Receipt(
            total: 0,
            currencyCode: "PHP",
            lineItems: [
                LineItem(name: "Milk", quantity: 2, unitPrice: Decimal(string: "50.25")!),
                LineItem(name: "Bread", quantity: 1, unitPrice: Decimal(string: "40.00")!),
            ]
        )
        XCTAssertEqual(MoneyRules.lineSum(receipt), Decimal(string: "140.50"))
    }

    func testDashboardTotalUsesPrintedTotalNotLineSum() {
        let receipt = Receipt(
            total: 100,
            currencyCode: "PHP",
            lineItems: [
                LineItem(name: "Item", quantity: 1, unitPrice: 90),
            ]
        )
        XCTAssertEqual(MoneyRules.dashboardTotal(receipt), 100)
    }

    func testMismatchReturnsDifferenceBeyondTolerance() {
        let result = MoneyRules.mismatch(
            lineSum: 90,
            printedTotal: 100,
            tolerance: Decimal(string: "0.01")!
        )
        XCTAssertEqual(result, 10)
    }

    func testMismatchNilWhenWithinTolerance() {
        let result = MoneyRules.mismatch(
            lineSum: 99.995,
            printedTotal: 100,
            tolerance: Decimal(string: "0.01")!
        )
        XCTAssertNil(result)
    }
}
