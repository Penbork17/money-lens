import XCTest
@testable import MoneyLens

final class PersonalClassifierTests: XCTestCase {
    typealias Ex = PersonalClassifier.Example

    func ex(_ text: String, _ category: String, kind: String? = "supermarket", corrected: Bool = true) -> Ex {
        Ex(text: text, storeKind: kind, storeKey: "puregold", category: category, corrected: corrected)
    }

    func testLearnsABrandFromCorrections() {
        let model = PersonalClassifier(examples: [
            ex("CENTURY TUNA ADOBO", "groceries"),
            ex("CENTURY TUNA HOT SPICY", "groceries"),
            ex("JOY DISH LIQUID", "household"),
            ex("ZONROX BLEACH", "household"),
        ])
        XCTAssertEqual(model.predict("CENTURY TUNA AFRITADA", storeKind: "supermarket", storeKey: "puregold")?.category,
                       "groceries", "a brand you corrected carries over to its other products")
        XCTAssertEqual(model.predict("JOY DISHWASHING KALAMANSI", storeKind: "supermarket", storeKey: "sm")?.category,
                       "household", "at another store too")
    }

    func testOneExampleIsNotEnough() {
        let model = PersonalClassifier(examples: [ex("LOLA REMEDIOS OIL", "health", corrected: false)])
        XCTAssertNil(model.predict("LOLA REMEDIOS OIL", storeKind: "supermarket", storeKey: "puregold"),
                     "a single saved guess can't take over")
    }

    func testUnknownWordsGetNoAnswer() {
        let model = PersonalClassifier(examples: [ex("CENTURY TUNA", "groceries"), ex("CENTURY TUNA", "groceries")])
        XCTAssertNil(model.predict("NEOZEP TABLET", storeKind: "supermarket", storeKey: "puregold"))
    }

    func testANewCorrectionOutweighsOldGuesses() {
        var examples = [ex("SPAM LITE", "produce", corrected: false), ex("SPAM CLASSIC", "produce", corrected: false)]
        XCTAssertEqual(PersonalClassifier(examples: examples)
            .predict("SPAM", storeKind: "supermarket", storeKey: "puregold")?.category, "produce")
        examples += [ex("SPAM LITE", "groceries"), ex("SPAM CLASSIC", "groceries")]
        XCTAssertEqual(PersonalClassifier(examples: examples)
            .predict("SPAM", storeKind: "supermarket", storeKey: "puregold")?.category, "groceries",
                       "corrections count three times a saved guess")
    }

    /// Wired into the classifier: beats the bundled model and keyword map.
    func testClassifierUsesWhatYouTaught() throws {
        let categories = CategoryID.allCases.map { MoneyLens.Category(id: $0.rawValue, name: $0.displayName, isBuiltIn: true) }
        let personal = PersonalClassifier(examples: [
            ex("BANANA CHIPS SWEET", "leisure"), ex("BANANA CHIPS SALTED", "leisure"),
        ])
        let service = ClassifierService(classifier: FallbackItemClassifier(), overrides: [], categories: categories,
                                        store: MerchantDirectory.find(name: "Puregold"), merchant: "Puregold",
                                        personal: personal)
        let resolved = service.resolve("Banana Chips Spicy")
        XCTAssertEqual(resolved.category?.id, "leisure")
        XCTAssertEqual(resolved.source, .personal)
    }
}

/// Training from saved receipts, as the app does on every scan.
@MainActor
final class PersonalTrainingTests: XCTestCase {
    func testLatestCorrectionRelabelsOlderReceipts() throws {
        let produce = MoneyLens.Category(id: "produce", name: "Fresh Market", isBuiltIn: true)
        let groceries = MoneyLens.Category(id: "groceries", name: "Groceries", isBuiltIn: true)
        func receipt(_ names: [String]) -> Receipt {
            Receipt(merchant: "Puregold", total: 10, currencyCode: "PHP", receiptCategory: nil, imageFilename: nil,
                    rawText: "", lineItems: names.map {
                        LineItem(name: $0, quantity: 1, unitPrice: 5, category: produce, printedName: $0)
                    })
        }
        // Saved twice as Fresh Market, then corrected once to Groceries.
        let receipts = [receipt(["SPAM LITE", "SPAM CLASSIC"]), receipt(["SPAM LITE"])]
        let overrides = [Override(itemKey: ItemKey.normalize("SPAM LITE"), category: groceries),
                         Override(itemKey: ItemKey.normalize("SPAM CLASSIC"), category: groceries)]
        let model = PersonalClassifier(receipts: receipts, overrides: overrides)
        XCTAssertEqual(model.predict("SPAM HOT", storeKind: nil, storeKey: "puregold")?.category, "groceries")
    }
}
