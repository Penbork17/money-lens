import XCTest
@testable import MoneyLens

final class KeywordItemClassifierTests: XCTestCase {
    func testBrandMapsToDining() {
        XCTAssertEqual(KeywordItemClassifier.classify("MCDONALD'S"), .dining)
        XCTAssertEqual(KeywordItemClassifier.classify("Jollibee Chickenjoy"), .dining)
    }

    func testMultiWordPhraseBeatsSingleWord() {
        XCTAssertEqual(KeywordItemClassifier.classify("Fried Chicken 1pc"), .dining)
        XCTAssertEqual(KeywordItemClassifier.classify("Chicken 1kg"), .produce)
    }

    func testStaplesAndSizesAreNormalized() {
        XCTAssertEqual(KeywordItemClassifier.classify("Well Milled Rice 5kg"), .groceries)
        XCTAssertEqual(KeywordItemClassifier.classify("Shampoo 200ml"), .essentials)
    }

    func testUnmatchedReturnsNil() {
        XCTAssertNil(KeywordItemClassifier.classify("Mystery Item"))
        XCTAssertNil(KeywordItemClassifier.classify(""))
    }

    func testRealStoreBrandsAreCategorized() {
        XCTAssertEqual(KeywordItemClassifier.classify("Mysan Sky Flakes"), .groceries)
        XCTAssertEqual(KeywordItemClassifier.classify("Nissin Eggnog Regular"), .groceries)
        XCTAssertEqual(KeywordItemClassifier.classify("Del Monte Ptt Crsporg"), .groceries)
        XCTAssertEqual(KeywordItemClassifier.classify("Sprite Can"), .groceries)
        XCTAssertEqual(KeywordItemClassifier.classify("Gardenia White Bread"), .groceries)
        XCTAssertEqual(KeywordItemClassifier.classify("Turon With Langka"), .dining)
        XCTAssertEqual(KeywordItemClassifier.classify("Alaxan Caplet"), .health)
    }

    func testServiceWinsThroughClassifierService() {
        let categories = CategoryID.allCases.map {
            MoneyLens.Category(id: $0.rawValue, name: $0.displayName, isBuiltIn: true)
        }
        struct NilClassifier: ItemClassifier {
            func classify(_ name: String) -> CategoryID? { nil }
        }
        let service = ClassifierService(classifier: NilClassifier(), overrides: [], categories: categories)
        XCTAssertEqual(service.category(for: "Haircut")?.builtInID, .services)
    }
}
