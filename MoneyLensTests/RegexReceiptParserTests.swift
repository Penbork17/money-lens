import XCTest
@testable import MoneyLens

final class RegexReceiptParserTests: XCTestCase {
    private let parser = RegexReceiptParser()

    func testItemizedWithQuantityMarkersProducesItemsAndTotal() throws {
        let lines = [
            "GROCERY MART",
            "Rice 2 x 50.00",
            "Milk 1 @ 120.00",
            "Bread 80.00",
            "TOTAL 300.00",
        ]

        let receipt = try parser.parse(lines: lines)

        XCTAssertEqual(receipt.total, Decimal(300))
        XCTAssertEqual(receipt.lines.count, 3)

        XCTAssertEqual(receipt.lines[0].name, "Rice")
        XCTAssertEqual(receipt.lines[0].quantity, Decimal(2))
        XCTAssertEqual(receipt.lines[0].unitPrice, Decimal(string: "50.00"))

        XCTAssertEqual(receipt.lines[1].name, "Milk")
        XCTAssertEqual(receipt.lines[1].quantity, Decimal(1))
        XCTAssertEqual(receipt.lines[1].unitPrice, Decimal(string: "120.00"))

        XCTAssertEqual(receipt.lines[2].name, "Bread")
        XCTAssertEqual(receipt.lines[2].quantity, Decimal(1))
        XCTAssertEqual(receipt.lines[2].unitPrice, Decimal(string: "80.00"))
    }

    func testQuantityAndPriceWithoutMarker() throws {
        let lines = [
            "Rice 2 50.00",
            "Eggs 3 10.00",
            "Oil 1 200.00",
            "TOTAL 330.00",
        ]

        let receipt = try parser.parse(lines: lines)

        XCTAssertEqual(receipt.total, Decimal(330))
        XCTAssertEqual(receipt.lines.count, 3)
        XCTAssertEqual(receipt.lines[0].name, "Rice")
        XCTAssertEqual(receipt.lines[0].quantity, Decimal(2))
        XCTAssertEqual(receipt.lines[0].unitPrice, Decimal(string: "50.00"))
    }

    func testNonItemizedProducesSingleOtherLineWithTotal() throws {
        let lines = [
            "ACME REPAIR SHOP",
            "Service fee 500.00",
            "TOTAL 500.00",
        ]

        let receipt = try parser.parse(lines: lines)

        XCTAssertEqual(receipt.total, Decimal(500))
        XCTAssertEqual(receipt.lines.count, 1)
        XCTAssertEqual(receipt.lines[0].name, "other")
        XCTAssertEqual(receipt.lines[0].quantity, Decimal(1))
        XCTAssertEqual(receipt.lines[0].unitPrice, Decimal(500))
    }

    func testFiltersVatSubtotalCashChangeLines() throws {
        let lines = [
            "STORE",
            "Rice 2 x 50.00",
            "Milk 1 @ 120.00",
            "Bread 80.00",
            "VAT 12.00",
            "Subtotal 300.00",
            "Cash 500.00",
            "Change 200.00",
            "TOTAL 300.00",
        ]

        let receipt = try parser.parse(lines: lines)

        XCTAssertEqual(receipt.total, Decimal(300))
        XCTAssertEqual(receipt.lines.count, 3)
        let names = receipt.lines.map { $0.name.lowercased() }
        for noise in ["vat", "subtotal", "cash", "change"] {
            XCTAssertFalse(names.contains { $0.contains(noise) }, "\(noise) leaked into items")
        }
    }

    func testTotalDetectionWithThousandsSeparatorAndAmountDue() throws {
        let lines = [
            "Rice 2 x 50.00",
            "Milk 1 @ 120.00",
            "Bread 80.00",
            "AMOUNT DUE 1,234.50",
        ]

        let receipt = try parser.parse(lines: lines)

        XCTAssertEqual(receipt.total, Decimal(string: "1234.50"))
    }

    func testUnreadableTextYieldsNilTotalAndNoLines() throws {
        let lines = [
            "THANK YOU",
            "HAVE A NICE DAY",
        ]

        let receipt = try parser.parse(lines: lines)

        XCTAssertNil(receipt.total)
        XCTAssertTrue(receipt.lines.isEmpty)
    }
}
