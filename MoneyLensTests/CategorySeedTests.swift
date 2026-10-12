import SwiftData
import XCTest
@testable import MoneyLens

final class CategorySeedTests: XCTestCase {
    func testSeedsTwelveBuiltIns() {
        let seeded = SeedCategories.make()
        XCTAssertEqual(seeded.count, 12)
        XCTAssertEqual(seeded.map(\.id), CategoryID.allCases.map(\.rawValue))
        XCTAssertEqual(seeded.compactMap(\.builtInID), CategoryID.allCases)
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
