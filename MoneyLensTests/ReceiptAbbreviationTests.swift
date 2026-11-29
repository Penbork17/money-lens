import XCTest
@testable import MoneyLens

/// Abbreviation decoding and categorization against strings printed on real
/// Philippine receipts (MoneyLensTests/Fixtures/Receipts).
final class ReceiptAbbreviationTests: XCTestCase {
    func testBundledTableLoads() {
        XCTAssertGreaterThan(ReceiptAbbreviations.pairs.count, 200)
        XCTAssertTrue(ReceiptAbbreviations.pairs.contains { $0 == ("sfgrd", "safeguard") })
    }

    func testParseSkipsCommentsAndHeader() {
        let pairs = ReceiptAbbreviations.parse("# note\nshort,full\n\nCKN, chicken\nbad\n")
        XCTAssertEqual(pairs.count, 1)
        XCTAssertEqual(pairs.first?.0, "ckn")
        XCTAssertEqual(pairs.first?.1, "chicken")
    }

    func testSplitsCamelCaseAndKeepsBrandCodesTogether() {
        XCTAssertEqual(RegexReceiptParser.splitCamelToken("JnJDwbryBlbryChsCk"), "JnJ Dwbry Blbry Chs Ck")
        XCTAssertEqual(RegexReceiptParser.splitCamelToken("BFrshTeryaki450g"), "BFrsh Teryaki 450g")
        XCTAssertEqual(RegexReceiptParser.splitCamelToken("H&SCoolMnt12x"), "H&S Cool Mnt 12 x")
        XCTAssertEqual(RegexReceiptParser.splitCamelToken("MonsterZeroUltra355mL"), "Monster Zero Ultra 355mL")
        XCTAssertEqual(RegexReceiptParser.splitCamelToken("Pic-A"), "Pic-A")
        XCTAssertEqual(RegexReceiptParser.splitCamelToken("MYSAN"), "MYSAN")
    }

    func testDecodesRealReceiptStrings() throws {
        XCTAssertEqual(try name(for: "JnJDwbryBlbryChsCk"), "Jack N Jill Dewberry Blueberry Cheese Cake")
        XCTAssertEqual(try name(for: "H&SCoolMnt12x"), "Head Shoulders Cool Menthol 12 X")
        XCTAssertEqual(try name(for: "SurfBarKlmnsi350"), "Surf Bar Kalamansi")
        XCTAssertEqual(try name(for: "Cpy Btrmilk Ckn Meal"), "Crispy Buttermilk Chicken Meal")
    }

    func testMangInasalIsNotDecodedAsMango() throws {
        XCTAssertEqual(KeywordItemClassifier.classify(try name(for: "Mang Inasal Pecho")), .dining)
    }

    func testConflictingKeywordsDeferToTheModel() {
        // A processed-food noun beats a produce word: the produce is the flavour.
        XCTAssertEqual(KeywordItemClassifier.classify("Coco Mango Pudding Cup"), .groceries)
        XCTAssertEqual(KeywordItemClassifier.classify("Papa Banana Catsup"), .groceries)
        XCTAssertNil(KeywordItemClassifier.classify("Surf Bar Kalamansi"))       // household vs produce
        XCTAssertEqual(KeywordItemClassifier.classify("McDonald Chicken Sandwich"), .dining)
        XCTAssertEqual(KeywordItemClassifier.classify("BANANA 1KG"), .produce)
    }

    func testPhraseBeatsSingleWordRegardlessOfListOrder() {
        // "beef" (produce) is listed before "corned beef" (groceries).
        XCTAssertEqual(KeywordItemClassifier.classify("Argentina Corned Beef 150g"), .groceries)
        XCTAssertEqual(KeywordItemClassifier.classify("Beef Brisket 1kg"), .produce)
    }

    /// End to end on every labelled line in Training/receipt_eval.csv: the
    /// parser decodes the printed string, then the app's real ClassifierService
    /// (keyword map, then the bundled CoreML model) picks the category.
    func testRealReceiptLinesAreCategorized() throws {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "receipt_eval", withExtension: "csv"))
        let rows = try String(contentsOf: url, encoding: .utf8)
            .split(whereSeparator: \.isNewline).dropFirst()
            .map { $0.split(separator: ",").map(String.init) }
        let classifier = try XCTUnwrap(CoreMLItemClassifier.loadFromBundle())
        let categories = CategoryID.allCases.map {
            MoneyLens.Category(id: $0.rawValue, name: $0.displayName, isBuiltIn: true)
        }
        let service = ClassifierService(classifier: classifier, overrides: [], categories: categories)

        var correct = 0
        var misses: [String] = []
        for row in rows {
            let decoded = try name(for: row[0])
            let got = service.category(for: decoded)?.id ?? "nil"
            if got == row[1] { correct += 1 } else { misses.append("\(row[0]) → \(decoded): want \(row[1]), got \(got)") }
        }
        let accuracy = Double(correct) / Double(rows.count)
        print("real-receipt accuracy \(correct)/\(rows.count)\n" + misses.joined(separator: "\n"))
        XCTAssertGreaterThanOrEqual(accuracy, Self.minimumAccuracy, misses.joined(separator: "\n"))
    }

    /// What Review would show for every real line: decoded text, then the
    /// name after the catalog. Prints a table; the expectations live in
    /// Training/name_eval.csv once written.
    func testRealReceiptNamesReport() throws {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "receipt_eval", withExtension: "csv"))
        let rows = try String(contentsOf: url, encoding: .utf8)
            .split(whereSeparator: \.isNewline).dropFirst()
            .map { $0.split(separator: ",").map(String.init) }
        let service = ClassifierService(classifier: FallbackItemClassifier(), overrides: [])
        var lines: [String] = []
        for row in rows {
            let decoded = try name(for: row[0])
            let resolved = service.resolve(decoded, printed: row[0])
            let shown = resolved.displayName ?? decoded
            lines.append("NAME| \(row[0]) | \(decoded) | \(shown) | \(resolved.nameIsGuess ? "guess" : "") | \(resolved.suggestions.joined(separator: "; "))")
        }
        print(lines.joined(separator: "\n"))
    }

    /// Floor for the end-to-end check; raise it as the model improves.
    private static let minimumAccuracy = 0.95

    private func name(for printed: String) throws -> String {
        let receipt = try RegexReceiptParser(currencyCode: "PHP")
            .parse(lines: ["STORE", "\(printed) 10.00", "TOTAL 10.00"])
        return try XCTUnwrap(receipt.lines.first?.name, "no item parsed from \(printed)")
    }
}
