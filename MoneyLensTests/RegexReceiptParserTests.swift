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

        XCTAssertEqual(receipt.merchant, "Grocery Mart")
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

    func testNonItemizedYieldsReceiptTotalZeroLinesAndMerchant() throws {
        let lines = [
            "ACME REPAIR SHOP",
            "Service fee 500.00",
            "TOTAL 500.00",
        ]

        let receipt = try parser.parse(lines: lines)

        XCTAssertEqual(receipt.total, Decimal(500))
        XCTAssertEqual(receipt.merchant, "Acme Repair Shop")
        XCTAssertTrue(receipt.lines.isEmpty)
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

    func testTotalSplitAcrossTwoLines() throws {
        let lines = [
            "GROCERY MART",
            "Rice 2 x 50.00",
            "Milk 1 @ 120.00",
            "Bread 80.00",
            "TOTAL",
            "300.00",
        ]

        let receipt = try parser.parse(lines: lines)

        XCTAssertEqual(receipt.total, Decimal(300))
    }

    func testIntegerNumberAfterTotalIsNotMistakenForTotal() throws {
        let lines = [
            "GROCERY MART",
            "Rice 2 x 50.00",
            "Milk 1 @ 120.00",
            "Bread 80.00",
            "TOTAL",
            "123456",
        ]

        let receipt = try parser.parse(lines: lines)

        XCTAssertNil(receipt.total)
    }

    func testDecodesAbbreviatedItemNames() throws {
        let lines = [
            "MCDONALDS",
            "1 Ckn McDo 150.00",
            "2 Fr Fries 80.00",
            "3 Coke 55.00",
            "TOTAL 475.00",
        ]

        let receipt = try parser.parse(lines: lines)

        XCTAssertEqual(receipt.lines.count, 3)
        let names = receipt.lines.map { $0.name.lowercased() }
        XCTAssertTrue(names.contains { $0.contains("chicken") && $0.contains("mcdonald") }, "got \(names)")
        XCTAssertTrue(names.contains { $0.contains("french") }, "got \(names)")
    }

    func testStripsTaxAndMetadataLeavingOnlyItems() throws {
        let lines = [
            "SM SUPERMARKET",
            "TIN 123-456-789-000",
            "OR NO 0001234",
            "Date: 2026-10-13",
            "Rice 2 x 50.00",
            "Milk 1 @ 120.00",
            "Bread 80.00",
            "VATABLE SALES 267.86",
            "VAT 32.14",
            "SERVICE FEE 50.00",
            "ECO BAG 5.00",
            "POINTS 5.00",
            "APPROVED 500.00",
            "TOTAL 300.00",
            "CASH 500.00",
            "CHANGE 200.00",
        ]

        let receipt = try parser.parse(lines: lines)

        XCTAssertEqual(receipt.merchant, "SM Supermarket", "known chains use their directory name")
        XCTAssertEqual(receipt.total, Decimal(300))
        XCTAssertEqual(Set(receipt.lines.map { $0.name.lowercased() }), ["rice", "milk", "bread"])
    }

    func testDecodesAndDisplaysFriendlyNames() throws {
        let lines = [
            "MCDONALDS",
            "1 CKN MCDO 150.00",
            "2 FR FRIES 80.00",
            "1 Shampoo 200ml 300.00",
            "TOTAL 530.00",
        ]

        let receipt = try parser.parse(lines: lines)
        let names = receipt.lines.map(\.name)

        XCTAssertTrue(names.contains("Chicken McDonald"), "got \(names)")
        XCTAssertTrue(names.contains("French Fries"), "got \(names)")
        XCTAssertTrue(names.contains("Shampoo"), "size token not stripped: \(names)")
    }

    func testSegmentsGluedItemNamesIntoKnownWords() throws {
        let lines = [
            "STORE",
            "1 nissineggnogreg 100.50",
            "1 chocolate 45.00",
            "TOTAL 145.50",
        ]

        let receipt = try parser.parse(lines: lines)
        let names = receipt.lines.map(\.name)

        XCTAssertTrue(names.contains("Nissin Eggnog Regular"), "glued name not segmented: \(names)")
        XCTAssertTrue(names.contains("Chocolate"), "plain word was mangled: \(names)")
    }

    func testLeavesUnknownGluedTokenUntouched() throws {
        // No full decomposition exists, so the token must survive unchanged.
        XCTAssertEqual(RegexReceiptParser.segmentGlued("zxqwvbn"), "zxqwvbn")
    }

    func testStripsTrailingItemCode() throws {
        let lines = [
            "STORE",
            "Rice 2 x 50.00",
            "Bread 0012 80.00",
            "Milk 120.00",
            "TOTAL 300.00",
        ]

        let receipt = try parser.parse(lines: lines)

        XCTAssertTrue(receipt.lines.map(\.name).contains("Bread"), "got \(receipt.lines.map(\.name))")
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

    func testParsesRealSupermarketReceiptWithSplitPriceColumn() throws {
        let lines = [
            "savemoreMARKET",
            "BASAK",
            "SANFORD MARKETING CORPORATION SAVEMORE MARKET BASAK #31 JP RIZAL ST BASAK, MANDAUE CITY CEBU PHILIPPINES VAT REG TIN# 207-961-175-00070 POS08-SN:A-59EB101606 Permit#FP052022-116-0331014-00070",
            "MIN#22052411500208642",
            "SALES INVOICE",
            "SI# 08-00036843",
            "Trans# 1072 0800037004",
            "12/19/2022 19:44",
            "#08",
            "L0002023",
            "1 Femme Tsu2P1y250",
            "68.75",
            "1 MYSAN SkyFlakes",
            "60.50",
            "3 NissinEggnogReg130 @33.50",
            "100.50",
            "1 JnJDwbryBlbrychsCk",
            "85.00",
            "1 GleeGrTeaTpste150",
            "49.75",
            "5 DelMontePttCrsporg @22.95",
            "114.75",
            "3 Sprite Can 320ml $34.50",
            "103.50",
            "1 GAR WhiteBreadRS",
            "82.00",
            "1 # Turon WithLangka",
            "25.00",
            "17 Item(s)",
            "BAGGER: 0",
            "TOTAL DUE",
            "PHP 689.75",
            "BDO ATM",
            "689.75",
            "Card No.: 483442XXXXXX3488",
            "AuthCode: 002364",
            "ORDER ID: HOLD0800000002",
            "VATable Sales",
            "VAT Amount",
            "Zero-Rated Sales",
            "VAT-Exempt Sales",
            "615.85",
            "73.90",
            "0.00",
            "0.00",
        ]

        let receipt = try parser.parse(lines: lines)

        XCTAssertEqual(receipt.merchant, "Savemore", "known chains use their directory name")
        XCTAssertEqual(receipt.total, Decimal(string: "689.75"))
        XCTAssertEqual(receipt.lines.count, 9)

        func item(_ needle: String) -> ParsedLineItem? {
            receipt.lines.first { $0.name.localizedCaseInsensitiveContains(needle) }
        }

        XCTAssertEqual(item("Sky Flakes")?.quantity, Decimal(1))
        XCTAssertEqual(item("Sky Flakes")?.unitPrice, Decimal(string: "60.50"))

        XCTAssertEqual(item("Nissin")?.quantity, Decimal(3))
        XCTAssertEqual(item("Nissin")?.unitPrice, Decimal(string: "33.50"))

        XCTAssertEqual(item("Del Monte")?.quantity, Decimal(5))
        XCTAssertEqual(item("Del Monte")?.unitPrice, Decimal(string: "22.95"))

        XCTAssertEqual(item("Sprite")?.quantity, Decimal(3))
        XCTAssertEqual(item("Sprite")?.unitPrice, Decimal(string: "34.50"))

        XCTAssertEqual(item("White Bread")?.unitPrice, Decimal(string: "82.00"))
        XCTAssertNotNil(item("Turon"), "got \(receipt.lines.map(\.name))")

        for line in receipt.lines where !["Nissin", "Del Monte", "Sprite"].contains(where: { line.name.localizedCaseInsensitiveContains($0) }) {
            XCTAssertEqual(line.quantity, Decimal(1), "\(line.name) quantity")
        }
    }

    func testMayaBrandLineIsAnItemButMayaPaymentIsNot() throws {
        let receipt = try RegexReceiptParser(currencyCode: "PHP").parse(lines: [
            "STORE", "MAYA ORIGINAL HOTCAKE 70.00", "TOTAL 70.00", "MAYA 70.00",
        ])
        XCTAssertEqual(receipt.lines.map(\.name), ["Maya Original Hotcake"])
    }

    func testDineInMarksAnUnknownStoreAsARestaurant() throws {
        let receipt = try RegexReceiptParser(currencyCode: "PHP").parse(lines: [
            "SARI SARAP KITCHEN", "Table: 4", "Sisig 250.00", "TOTAL 250.00",
        ])
        XCTAssertEqual(receipt.store?.kind, .restaurant)
        XCTAssertFalse(RegexReceiptParser.looksLikeRestaurant(["VATable Sales 857.14", "Vegetable Oil 1L 95.00"]))
    }
}

/// Layouts from real receipts, as text, so they run without OCR.
final class ReceiptLayoutTests: XCTestCase {
    let parser = RegexReceiptParser(currencyCode: "PHP")

    func testPriceAndTotalColumns() throws {
        let r = try parser.parse(lines: [
            "MCDONALD'S", "QTY ITEM PRICE TOTAL",
            "2 Hashbrown 53.00 106.00", "1 BFF SSF BBQ 206.00 206.00",
            "VOIDED: 1 Regular Fries 50.00", "Take-Out Total 312.00", "Change 0.00",
        ])
        XCTAssertEqual(r.total, 312)
        XCTAssertEqual(r.lines.map(\.unitPrice), [53, 206])
        XCTAssertEqual(r.lines.map(\.quantity), [2, 1])
        XCTAssertFalse(r.lines.contains { $0.name.contains("53") || $0.name.contains("Fries") })
    }

    func testCurrencyPrefixAndPumpLine() throws {
        let r = try parser.parse(lines: [
            "PETRON", "Petron XTRA ADVANCE Php200.00", "6.3291 @ Php31.60",
            "TOTAL AMOUNT TO BE PAID Cash (PHP) Tendered Change Php200.00 Php200.00 Php0.00",
        ])
        XCTAssertEqual(r.total, 200)
        XCTAssertEqual(r.lines.count, 1)
        XCTAssertEqual(r.lines.first?.name, "Petron Xtra Advance")
    }

    func testTotalMatchingItemsBeatsMisreadTotal() throws {
        let r = try parser.parse(lines: [
            "UNCLE JOHN'S", "MACTYPEWRTSHR25S 39.00 V", "CASH TOTAL P39 P100", "Total 39.20",
        ])
        XCTAssertEqual(r.total, 39)
    }

    func testZeroPricedLinesAreNotItems() throws {
        let r = try parser.parse(lines: ["STORE", "Rice 50.00", "Chang!? 0.00", "FREE Camote Fries 0.00", "TOTAL 50.00"])
        XCTAssertEqual(r.lines.map(\.name), ["Rice", "Free Camote Fries"])
    }
}
