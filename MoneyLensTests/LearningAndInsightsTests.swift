import SwiftData
import XCTest
@testable import MoneyLens

final class LearningAndInsightsTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext!
    private var categories: [MoneyLens.Category] = []

    override func setUpWithError() throws {
        container = try ModelContainer(
            for: Receipt.self, LineItem.self, MoneyLens.Category.self, Override.self, LearnedStore.self, Budget.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        context = ModelContext(container)
        categories = SeedCategories.make()
        categories.forEach(context.insert)
    }

    private func category(_ id: CategoryID) -> MoneyLens.Category { categories.first { $0.builtInID == id }! }

    private struct NilClassifier: ItemClassifier {
        func classify(_ name: String) -> CategoryID? { nil }
    }

    private func service(store: Merchant? = nil) throws -> ClassifierService {
        ClassifierService(classifier: NilClassifier(), overrides: try context.fetch(FetchDescriptor<Override>()),
                          categories: categories, store: store)
    }

    // MARK: Renames

    func testRenameIsAppliedToTheNextReceiptThatPrintsTheSameText() throws {
        OverrideStore.recordRename(printed: "Gleegrtea Tpste 150", displayName: "Glee Green Tea Toothpaste",
                                   category: category(.essentials), into: context)
        let resolved = try service().resolve("GLEEGRTEA TPSTE 200")
        XCTAssertEqual(resolved.displayName, "Glee Green Tea Toothpaste")
        XCTAssertEqual(resolved.category?.builtInID, .essentials)
        XCTAssertEqual(resolved.source, .learned)
    }

    func testCommitRenamesOnlyRecordsChangedNames() throws {
        let renamed = LineItem(name: "Magcs Chixthigh", unitPrice: 5, category: category(.produce), printedName: "Magcs Chixthigh")
        let receipt = Receipt(merchant: "Store", total: 10, currencyCode: "PHP", lineItems: [
            renamed,
            LineItem(name: "Rice", unitPrice: 5, printedName: "Rice"),
        ])
        context.insert(receipt)
        renamed.name = "Magnolia Chicken Thigh"   // the user types over the scanned name
        Learning.commitRenames(in: receipt, into: context)
        let overrides = try context.fetch(FetchDescriptor<Override>())
        XCTAssertEqual(overrides.count, 1)
        XCTAssertEqual(overrides.first?.displayName, "Magnolia Chicken Thigh")
        XCTAssertEqual(overrides.first?.itemKey, "magcs chixthigh")
    }

    // MARK: Needs a look

    func testGuessesAreFlaggedAndConfidentAnswersAreNot() throws {
        let mercury = MerchantDirectory.stores.first { $0.name == "Mercury Drug" }
        XCTAssertTrue(try service(store: mercury).resolve("Zyx Unreadable").needsReview)
        XCTAssertTrue(try service().resolve("Zyx Unreadable").needsReview)
        XCTAssertFalse(try service(store: mercury).resolve("Safeguard Pure White").needsReview)
    }

    func testTeachingACategoryClearsTheFlagAndIsRemembered() throws {
        let item = LineItem(name: "Kakanin Bilao", unitPrice: 250, category: category(.other),
                            printedName: "KKNN BILAO", needsReview: true)
        context.insert(item)
        Learning.teachCategory(category(.dining), for: item, into: context)
        XCTAssertFalse(item.needsReview)
        XCTAssertEqual(try service().resolve("KKNN BILAO").category?.builtInID, .dining)
    }

    // MARK: Learned stores

    func testTeachingAStoreResortsItsItemsAndIsFoundNextTime() throws {
        let item = LineItem(name: "Adobo Rice", unitPrice: 90, category: category(.other), needsReview: true)
        let receipt = Receipt(merchant: "Aling Nena's Carinderia", total: 90, currencyCode: "PHP", lineItems: [item])
        context.insert(receipt)
        Learning.teachStore(kind: .restaurant, for: receipt, into: context)

        XCTAssertEqual(item.category?.builtInID, .dining)
        XCTAssertFalse(item.needsReview)
        XCTAssertEqual(receipt.storeKind, "restaurant")

        let learned = try context.fetch(FetchDescriptor<LearnedStore>()).map(\.merchant)
        let parsed = try RegexReceiptParser(learnedStores: learned)
            .parse(lines: ["ALING NENA'S CARINDERIA", "Pancit Bihon 60.00", "TOTAL 60.00"])
        XCTAssertEqual(parsed.store?.kind, .restaurant)
    }

    // MARK: Budgets

    func testBudgetLevels() {
        XCTAssertEqual(BudgetStatus.make(spent: 500, limit: 1000)?.level, .comfortable)
        XCTAssertEqual(BudgetStatus.make(spent: 900, limit: 1000)?.level, .close)
        XCTAssertEqual(BudgetStatus.make(spent: 1200, limit: 1000)?.level, .over)
        XCTAssertEqual(BudgetStatus.make(spent: 1200, limit: 1000)?.remaining, -200)
        XCTAssertNil(BudgetStatus.make(spent: 10, limit: nil))
        XCTAssertNil(BudgetStatus.make(spent: 10, limit: 0))
    }

    // MARK: Search

    func testSearchMatchesItemsIgnoringAccentsAndFiltersByCategory() {
        let grocery = Receipt(merchant: "SM Supermarket", total: 150, currencyCode: "PHP", lineItems: [
            LineItem(name: "Piña Juice", unitPrice: 50, category: category(.groceries)),
            LineItem(name: "Safeguard", unitPrice: 100, category: category(.essentials)),
        ])
        let fuel = Receipt(merchant: "Petron", total: 1000, currencyCode: "PHP", receiptCategory: category(.transport))
        let all = [grocery, fuel]

        XCTAssertEqual(ReceiptSearch(text: "pina").results(in: all).map(\.merchant), ["SM Supermarket"])
        XCTAssertEqual(ReceiptSearch(text: "petron").results(in: all).count, 1)

        let personal = ReceiptSearch(categoryID: "essentials")
        XCTAssertEqual(personal.results(in: all).map(\.merchant), ["SM Supermarket"])
        XCTAssertEqual(personal.amount(of: grocery), 100)
        XCTAssertEqual(personal.totals(of: personal.results(in: all)).first?.total, 100)
    }

    // MARK: Trends

    func testMonthlyTrendsGroupSmallCategoriesAndFindMovers() throws {
        let calendar = Calendar(identifier: .gregorian)
        let now = calendar.date(from: DateComponents(year: 2026, month: 11, day: 15))!
        let lastMonth = calendar.date(byAdding: .month, value: -1, to: now)!
        func receipt(_ date: Date, _ items: [(CategoryID, Decimal)]) -> Receipt {
            Receipt(date: date, total: items.reduce(0) { $0 + $1.1 }, currencyCode: "PHP",
                    lineItems: items.map { LineItem(name: "x", unitPrice: $0.1, category: category($0.0)) })
        }
        let receipts = [
            receipt(now, [(.groceries, 500), (.dining, 300), (.pets, 10)]),
            receipt(lastMonth, [(.groceries, 200), (.dining, 900)]),
        ]
        let slices = TrendStats.monthly(receipts, months: 6, top: 2, currency: "PHP", now: now, calendar: calendar)
        XCTAssertEqual(Set(slices.map(\.key)), ["groceries", "dining", TrendStats.otherKey])
        XCTAssertEqual(TrendStats.months(6, endingAt: now, calendar: calendar).count, 6)

        let movers = TrendStats.movers(receipts, currency: "PHP", now: now, calendar: calendar)
        XCTAssertEqual(movers.first?.category?.builtInID, .dining)
        XCTAssertEqual(movers.first?.change, -600)
    }

    // MARK: Export

    func testReceiptsCSVQuotesAndGuardsFormulas() {
        let receipt = Receipt(merchant: "Max's, Makati", total: 300, currencyCode: "PHP", lineItems: [
            LineItem(name: "=HYPERLINK(\"x\")", quantity: 2, unitPrice: 150, category: category(.dining)),
        ])
        let lines = SettingsStore.exportReceiptsCSV([receipt]).split(separator: "\n").map(String.init)
        XCTAssertEqual(lines.first, "Date,Store,Item,Quantity,Unit price,Amount,Category,Receipt total,Currency")
        XCTAssertTrue(lines[1].contains("\"Max's, Makati\""))
        XCTAssertTrue(lines[1].contains("\"'=HYPERLINK(\"\"x\"\")\""), lines[1])
        XCTAssertTrue(lines[1].hasSuffix(",2,150,300,Dining,300,PHP"), lines[1])
        XCTAssertEqual(SettingsStore.csvField("-5"), "-5", "negative numbers are not formulas")
    }

    func testPreviousPeriodIsTheOneBefore() {
        let calendar = Calendar(identifier: .gregorian)
        let now = calendar.date(from: DateComponents(year: 2026, month: 1, day: 10))!
        let previous = SpendingPeriod.month.previousInterval(before: now, calendar: calendar)
        XCTAssertEqual(calendar.component(.month, from: previous!.start), 12)
        XCTAssertEqual(calendar.component(.year, from: previous!.start), 2025)
        XCTAssertNil(SpendingPeriod.all.previousInterval(before: now, calendar: calendar))
    }
}
