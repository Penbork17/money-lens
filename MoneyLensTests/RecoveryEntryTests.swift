import XCTest
@testable import MoneyLens

final class RecoveryEntryTests: XCTestCase {
    func testManualEntryRejectsEmptyTotal() {
        var draft = ManualReceiptDraft()
        draft.merchant = "Coffee Shop"
        draft.totalText = ""

        XCTAssertFalse(draft.isValid)
        XCTAssertEqual(draft.validationError, "Enter a total amount")

        draft.totalText = "12.50"
        XCTAssertTrue(draft.isValid)
    }

    func testManualEntryRequiresMerchant() {
        var draft = ManualReceiptDraft()
        draft.totalText = "12.50"

        XCTAssertFalse(draft.isValid)
        XCTAssertEqual(draft.validationError, "Enter a merchant")
    }
}
