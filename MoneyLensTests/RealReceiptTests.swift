import XCTest
import CoreImage
@testable import MoneyLens

/// Phone photos of real receipts (Fixtures/RealReceipts), run through the
/// same scanner the app uses. Each pins a layout that used to break.
final class RealReceiptTests: XCTestCase {
    func scan(_ name: String) async throws -> ParsedReceipt {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg"))
        let image = try XCTUnwrap(CIImage(contentsOf: url))
        let result = try await ReceiptScanner().scan(image, isScanned: false, parser: RegexReceiptParser(currencyCode: "PHP"))
        return try XCTUnwrap(result).parsed
    }

    func sum(_ receipt: ParsedReceipt) -> Decimal {
        receipt.lines.reduce(0) { $0 + $1.unitPrice * $1.quantity }
    }

    /// QTY / ITEM / PRICE / TOTAL columns, a "Take-Out Total", a voided item
    /// and a "Change 0.00" line.
    func testMcDonaldsPriceAndTotalColumns() async throws {
        let receipt = try await scan("real-mcdonalds")
        XCTAssertEqual(receipt.store?.name, "McDonald's")
        XCTAssertEqual(receipt.total, 482)
        XCTAssertEqual(receipt.lines.count, 4, "\(receipt.lines.map(\.name))")
        XCTAssertEqual(sum(receipt), 482, "items add up to the take-out total")
        for line in receipt.lines {
            XCTAssertNil(line.name.range(of: #"\d+\.\d{2}"#, options: .regularExpression),
                         "price column left in the name: \(line.name)")
        }
    }

    /// "Php200.00", a "6.3291 @ Php31.60" pump line, and OCR merging the
    /// total, cash and change labels into one line.
    func testPetronFuelReceipt() async throws {
        let receipt = try await scan("real-petron")
        XCTAssertEqual(receipt.total, 200)
        XCTAssertEqual(receipt.lines.count, 1, "\(receipt.lines.map(\.name))")
        XCTAssertEqual(receipt.lines.first?.unitPrice, 200)
        XCTAssertFalse(receipt.lines.first?.name.lowercased().contains("php") ?? true)
    }

    /// The final "Total" is misread (39.20); the "TOTAL P39" line shares a row
    /// with CASH. The total matching the items wins.
    func testUncleJohnsMisreadTotal() async throws {
        let receipt = try await scan("real-unclejohns")
        XCTAssertEqual(receipt.total, 39)
        XCTAssertEqual(receipt.lines.count, 1)
        XCTAssertEqual(sum(receipt), 39)
    }
}
