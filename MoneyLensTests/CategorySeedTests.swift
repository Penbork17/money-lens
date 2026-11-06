import SwiftData
import XCTest
@testable import MoneyLens

final class CategorySeedTests: XCTestCase {
    func testSeedsEveryBuiltInInDisplayOrder() {
        let seeded = SeedCategories.make()
        XCTAssertEqual(seeded.count, CategoryID.allCases.count)
        XCTAssertEqual(Set(CategoryID.displayOrder), Set(CategoryID.allCases), "displayOrder misses a case")
        XCTAssertEqual(seeded.compactMap(\.builtInID), CategoryID.displayOrder)
    }

    func testSyncAddsNewBuiltInsAndKeepsUserRenamesAndCustomCategories() {
        // An install from before transport/bills/school/pets/leisure existed.
        let old = ["groceries", "produce", "dining", "essentials", "household", "hardware",
                   "electronics", "furniture", "health", "shopping", "services", "other"]
        var existing = old.enumerated().map { index, id in
            Category(id: id, name: id == "dining" ? "Eating Out" : id.capitalized, isBuiltIn: true, order: index)
        }
        let custom = MoneyLens.Category(id: "custom-1", name: "Gifts", isBuiltIn: false, order: 12)
        existing.append(custom)

        var inserted: [MoneyLens.Category] = []
        SeedCategories.sync(existing) { inserted.append($0) }

        XCTAssertEqual(Set(inserted.map(\.id)), ["transport", "bills", "school", "pets", "leisure"])
        XCTAssertEqual(existing.first { $0.id == "shopping" }?.name, "Clothing & Fashion")
        XCTAssertEqual(existing.first { $0.id == "dining" }?.name, "Eating Out", "user rename overwritten")
        XCTAssertEqual(custom.order, CategoryID.displayOrder.count)

        var again: [MoneyLens.Category] = []
        SeedCategories.sync(existing + inserted) { again.append($0) }
        XCTAssertTrue(again.isEmpty, "sync is not idempotent")
    }

    func testRelationshipDeleteRules() throws {
        let container = try ModelContainer(
            for: Receipt.self, LineItem.self, Category.self, Override.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = ModelContext(container)
        let category = SeedCategories.make().first { $0.builtInID == .other }!
        context.insert(category)
        let item = LineItem(name: "Milk", quantity: 2, unitPrice: Decimal(string: "50.25")!, category: category)
        let receipt = Receipt(total: Decimal(string: "100.50")!, currencyCode: "PHP", receiptCategory: category, lineItems: [item])
        context.insert(receipt)
        try context.save()

        XCTAssertEqual(item.lineTotal, Decimal(string: "100.50"))

        context.delete(category)
        try context.save()
        XCTAssertNil(try context.fetch(FetchDescriptor<LineItem>()).first?.category)
        XCTAssertNil(try context.fetch(FetchDescriptor<Receipt>()).first?.receiptCategory)

        context.delete(receipt)
        try context.save()
        XCTAssertTrue(try context.fetch(FetchDescriptor<LineItem>()).isEmpty)
    }
}
