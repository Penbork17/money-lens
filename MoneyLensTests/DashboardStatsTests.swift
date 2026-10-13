import XCTest
@testable import MoneyLens

final class DashboardStatsTests: XCTestCase {

    func testTotalsGroupByCurrencyRatherThanBlending() {
        let php = Receipt(total: Decimal(100), currencyCode: "PHP")
        let usd = Receipt(total: Decimal(50), currencyCode: "USD")

        let totals = DashboardStats.totalsByCurrency([php, usd])

        XCTAssertEqual(totals.count, 2)
        XCTAssertEqual(totals.first { $0.currency == "PHP" }?.total, Decimal(100))
        XCTAssertEqual(totals.first { $0.currency == "USD" }?.total, Decimal(50))
    }

    func testCategoryTotalsUseLineItemCategoriesForItemizedReceipts() {
        let groceries = Category(id: "groceries", name: "Groceries", isBuiltIn: true)
        let rice = LineItem(name: "Rice", unitPrice: Decimal(30), category: groceries)
        let milk = LineItem(name: "Milk", unitPrice: Decimal(20), category: groceries)
        let receipt = Receipt(total: Decimal(50), currencyCode: "PHP", lineItems: [rice, milk])

        let totals = DashboardStats.categoryTotals([receipt])

        XCTAssertEqual(totals.count, 1)
        XCTAssertEqual(totals.first?.category?.id, "groceries")
        XCTAssertEqual(totals.first?.total, Decimal(50))
        XCTAssertEqual(totals.first?.currency, "PHP")
    }

    func testCategoryTotalsUseReceiptCategoryForNonItemized() {
        let services = Category(id: "services", name: "Services", isBuiltIn: true)
        let receipt = Receipt(total: Decimal(500), currencyCode: "PHP", receiptCategory: services)

        let totals = DashboardStats.categoryTotals([receipt])

        XCTAssertEqual(totals.count, 1)
        XCTAssertEqual(totals.first?.category?.id, "services")
        XCTAssertEqual(totals.first?.total, Decimal(500))
    }

    func testCategoryTotalsKeepCurrenciesSeparate() {
        let groceries = Category(id: "groceries", name: "Groceries", isBuiltIn: true)
        let php = Receipt(total: Decimal(100), currencyCode: "PHP", receiptCategory: groceries)
        let usd = Receipt(total: Decimal(50), currencyCode: "USD", receiptCategory: groceries)

        let totals = DashboardStats.categoryTotals([php, usd])

        XCTAssertEqual(totals.count, 2)
        XCTAssertEqual(totals.first { $0.currency == "PHP" }?.total, Decimal(100))
        XCTAssertEqual(totals.first { $0.currency == "USD" }?.total, Decimal(50))
    }
}
