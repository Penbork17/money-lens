import XCTest
import SwiftData
@testable import MoneyLens

/// Working out what a shortened receipt line means: the word matcher, the
/// product catalog, past purchases, and what Review shows.
final class NameMatcherTests: XCTestCase {
    // MARK: Word matcher

    func testShortFormsMatchTheirWords() {
        XCTAssertEqual(NameMatcher.wordScore("chicken", "chicken"), 1)
        XCTAssertGreaterThan(NameMatcher.wordScore("teriy", "teriyaki"), 0.9)    // start of the word
        XCTAssertGreaterThan(NameMatcher.wordScore("hlds", "holds"), 0.8)        // letters in order
        XCTAssertGreaterThan(NameMatcher.wordScore("dwbry", "dewberry"), 0.7)    // letters in order
        XCTAssertGreaterThan(NameMatcher.wordScore("tpste", "toothpaste"), 0.6)
        XCTAssertGreaterThan(NameMatcher.wordScore("sulfr", "sulfur"), 0.8)
        XCTAssertEqual(NameMatcher.wordScore("dwbry", "blueberry"), 0)           // first letter must agree
        XCTAssertEqual(NameMatcher.wordScore("tpste", "tea"), 0)
    }

    func testGluedAndSplitWordsAlign() {
        let mysan = NameMatcher.align(tokens: ["mysan", "sky", "flakes"], words: ["my", "san", "sky", "flakes"])
        XCTAssertEqual(mysan.unexplained, 0)
        XCTAssertGreaterThan(mysan.score, 0.9)
        let cake = NameMatcher.align(tokens: ["chs", "ck"], words: ["cheesecake"])
        XCTAssertEqual(cake.unexplained, 0)
    }

    func testStoreWordsAreFree() {
        let tokens = NameMatcher.tokens("Chickenjoy")
        let words = NameMatcher.tokens("Jollibee Chickenjoy")
        XCTAssertEqual(NameMatcher.score(tokens: tokens, words: words, free: ["jollibee"]), 1)
        XCTAssertLessThan(NameMatcher.score(tokens: tokens, words: words), 1)
    }

    func testSizesAreNotWords() {
        XCTAssertEqual(NameMatcher.tokens("Yakult Light 5s 80ml x3"), ["yakult", "light"])
        XCTAssertEqual(NameMatcher.tokens("Dr. Wong's Sulfur Soap"), ["dr", "wongs", "sulfur", "soap"])
    }

    // MARK: Choosing a name

    private let catalog = ProductCatalog([
        ("Jack n Jill Dewberry Blueberry Cheesecake", .groceries),
        ("Jack n Jill Dewberry Strawberry", .groceries),
        ("Dr. Wong's Sulfur Soap", .essentials),
        ("Bounty Fresh Teriyaki Chicken", .produce),
        ("Pork Liempo Sliced", .produce),
        ("Panda Ballpen", .school),
        ("Lady's Choice Mayonnaise", .groceries),
        ("Lady's Choice Real Mayonnaise", .groceries),
        ("Glee Toothpaste", .essentials),
        ("Nissin Eggnog Cookies", .groceries),
        ("Nissin Eggnog Wafer", .groceries),
    ])

    func testShortenedLineGetsTheCatalogName() {
        let chooser = NameChooser(catalog: catalog)
        // What the decoder makes of "JnJDwbryBlbryChsCk".
        let decoded = "Jack N Jill Dewberry Blueberry Cheese Cake"
        let choice = chooser.choose(decoded: decoded, printed: "JnJDwbryBlbryChsCk")
        XCTAssertEqual(choice.name, "Jack n Jill Dewberry Blueberry Cheesecake")
        XCTAssertEqual(choice.source, .catalog)
        XCTAssertFalse(choice.isGuess)
        XCTAssertEqual(choice.catalogCategory, .groceries)
        XCTAssertTrue(choice.suggestions.contains(decoded), "the decoded text stays one tap away")
    }

    func testHeavilyShortenedLineIsOnlyAGuess() {
        // Left undecoded, every word is a short form: worth showing, not certain.
        let choice = NameChooser(catalog: catalog).choose(decoded: "Jack N Jill Dwbry Blbry Chs Ck", printed: "JnJDwbryBlbryChsCk")
        XCTAssertEqual(choice.name, "Jack n Jill Dewberry Blueberry Cheesecake")
        XCTAssertTrue(choice.isGuess)
    }

    func testTruncatedLineMayGainLeftOutWords() {
        let choice = NameChooser(catalog: catalog).choose(decoded: "Bounty Fresh Teriyaki", printed: "BFrshTeryaki450g")
        XCTAssertEqual(choice.name, "Bounty Fresh Teriyaki Chicken")
    }

    func testPlainLineKeepsItsWords() {
        // Nothing was shortened: don't invent "Sliced", don't drop "Black".
        XCTAssertEqual(NameChooser(catalog: catalog).choose(decoded: "Pork Liempo").name, "Pork Liempo")
        XCTAssertEqual(NameChooser(catalog: catalog).choose(decoded: "Panda Ballpen Black").name, "Panda Ballpen Black")
    }

    func testPlainLineTakesABetterSpellingOfTheSameWords() {
        let choice = NameChooser(catalog: catalog).choose(decoded: "Dr Wongs Sulfur Soap")
        XCTAssertEqual(choice.name, "Dr. Wong's Sulfur Soap")
        XCTAssertFalse(choice.isGuess)
    }

    func testUnexplainedWordsKeepTheDecodedName() {
        // "Gr Tea" isn't in "Glee Toothpaste": offer it, don't rename to it.
        let choice = NameChooser(catalog: catalog).choose(decoded: "Glee Gr Tea Toothpaste", printed: "GleeGrTeaTpste150")
        XCTAssertEqual(choice.name, "Glee Gr Tea Toothpaste")
        XCTAssertEqual(choice.source, .printed)
        XCTAssertEqual(choice.suggestions.first, "Glee Toothpaste")
    }

    func testCloseRivalsMakeABestGuess() {
        // The receipt cut the name off before "Cookies" or "Wafer".
        let choice = NameChooser(catalog: catalog).choose(decoded: "Nissin Eggnog", printed: "NssnEgnog")
        XCTAssertTrue(choice.isGuess)
        XCTAssertEqual(choice.catalogCategory, .groceries, "both candidates are groceries")
        XCTAssertEqual(Set([choice.name] + choice.suggestions).intersection(["Nissin Eggnog Cookies", "Nissin Eggnog Wafer"]).count, 2)
    }

    func testGuessAcrossCategoriesLeavesTheCategoryOpen() {
        let mixed = ProductCatalog([("Green Tea Drink", .groceries), ("Green Tea Soap", .essentials)])
        let choice = NameChooser(catalog: mixed).choose(decoded: "Green Tea", printed: "GrnTea")
        XCTAssertTrue(choice.isGuess)
        XCTAssertNil(choice.catalogCategory, "a guess between categories doesn't decide the category")
    }

    func testLeftoverSizeTextDoesNotBlockAMatch() {
        let choice = NameChooser(catalog: catalog).choose(decoded: "Lady Choice Mayonnaise 270 Mlx 3", printed: "LadyChoicMyo270mlx3")
        XCTAssertEqual(choice.source, .catalog)
        XCTAssertTrue(choice.name.hasPrefix("Lady's Choice"))
    }

    func testBundledCatalogLoads() {
        XCTAssertGreaterThan(ProductCatalog.bundled.products.count, 3000)
    }

    // MARK: Past purchases

    private func purchase(_ printed: String, name: String, price: Decimal, store: String = "Savemore") -> PurchaseHistory.Purchase {
        .init(storeKey: ItemKey.normalize(store), printed: printed, name: name, category: nil,
              categoryIsSettled: true, unitPrice: price)
    }

    func testPastPurchaseAtTheSameStoreIsReused() {
        let history = PurchaseHistory([purchase("Magcs Drumstick", name: "Magnolia Chicken Drumstick", price: 189)])
        let choice = NameChooser(catalog: catalog, history: history)
            .choose(decoded: "Mag Cs Drumstick", store: "Savemore", unitPrice: 192)
        XCTAssertEqual(choice.name, "Magnolia Chicken Drumstick")
        XCTAssertEqual(choice.source, .history)
    }

    func testPastPurchaseNeedsTheSameStoreAndAClosePrice() {
        let history = PurchaseHistory([purchase("Magcs Drumstick", name: "Magnolia Chicken Drumstick", price: 189)])
        XCTAssertNil(history.match(printed: "Magcs Drumstick", store: "Puregold", unitPrice: 189))
        XCTAssertNotNil(history.match(printed: "Magcs Drumstick", store: "Savemore", unitPrice: 400),
                        "a near-identical line needs no price check")
        XCTAssertNil(history.match(printed: "Magcs Wings", store: "Savemore", unitPrice: 189))
        XCTAssertTrue(PurchaseHistory.isClose(189, 199))
        XCTAssertFalse(PurchaseHistory.isClose(189, 400))
    }

    // MARK: Learning

    @MainActor
    func testAppChosenNamesAreNotLearnedButPickedOnesAre() throws {
        let container = try ModelContainer(for: Receipt.self, LineItem.self, MoneyLens.Category.self, Override.self,
                                           LearnedStore.self, Budget.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        let auto = LineItem(name: "Dr. Wong's Sulfur Soap", unitPrice: 72, printedName: "Dr Wongs Sulfur Sp",
                            receiptText: "DrWongsSulfrSp135")
        let guess = LineItem(name: "Lady's Choice Mayonnaise", unitPrice: 89, printedName: "Lady Choice Mayonnaise",
                             receiptText: "LadyChoicMyo270ml", nameIsGuess: true,
                             nameSuggestions: ["Lady's Choice Real Mayonnaise"])
        let receipt = Receipt(merchant: "Savemore", total: 161, currencyCode: "PHP", lineItems: [auto, guess])
        context.insert(receipt)

        Learning.commitRenames(in: receipt, into: context)
        XCTAssertTrue(try context.fetch(FetchDescriptor<Override>()).isEmpty, "the app's own names aren't corrections")

        Learning.chooseName("Lady's Choice Real Mayonnaise", for: guess, into: context)
        XCTAssertFalse(guess.nameIsGuess)
        Learning.commitRenames(in: receipt, into: context)
        let learned = try context.fetch(FetchDescriptor<Override>())
        XCTAssertEqual(learned.map(\.displayName), ["Lady's Choice Real Mayonnaise"])
    }
}
