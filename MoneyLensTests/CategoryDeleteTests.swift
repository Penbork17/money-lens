import SwiftData
import XCTest
@testable import MoneyLens

final class CategoryDeleteTests: XCTestCase {
    private func makeContext() throws -> ModelContext {
        let container = try ModelContainer(
            for: Receipt.self, LineItem.self, Category.self, Override.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        return ModelContext(container)
    }

    func testDeleteReassignsItemsReceiptsAndOverridesToOther() throws {
        let context = try makeContext()
        let other = SeedCategories.make().first { $0.builtInID == .other }!
        context.insert(other)
        let target = Category(id: "custom-kitchen", name: "Kitchen", isBuiltIn: false)
        context.insert(target)
        try context.save()

        let item = LineItem(name: "Pan", unitPrice: Decimal(10), category: target)
        let receipt = Receipt(total: Decimal(10), currencyCode: "PHP", receiptCategory: target, lineItems: [item])
        let override = Override(itemKey: "pan", category: target)
        context.insert(receipt)
        context.insert(override)
        try context.save()

        SettingsStore.deleteCategory(target, into: context)
        try context.save()

        XCTAssertEqual(try context.fetch(FetchDescriptor<LineItem>()).first?.category?.id, "other")
        XCTAssertEqual(try context.fetch(FetchDescriptor<Receipt>()).first?.receiptCategory?.id, "other")
        XCTAssertEqual(try context.fetch(FetchDescriptor<Override>()).first?.category?.id, "other")
        let remaining: [MoneyLens.Category] = try context.fetch(FetchDescriptor<MoneyLens.Category>())
        XCTAssertFalse(remaining.contains { $0.id == "custom-kitchen" })
    }

    func testAddCategoryGeneratesUniqueNonBuiltInId() throws {
        let context = try makeContext()
        let first = SettingsStore.addCategory(name: "Kitchen", into: context)
        let second = SettingsStore.addCategory(name: "Kids", into: context)

        XCTAssertNotNil(first)
        XCTAssertNotNil(second)
        XCTAssertNotEqual(first?.id, second?.id)
        XCTAssertEqual(first?.isBuiltIn, false)
        XCTAssertEqual(second?.isBuiltIn, false)
        XCTAssertNil(SettingsStore.addCategory(name: "   ", into: context))
    }

    func testExportCSVIsCreateMLReady() throws {
        let context = try makeContext()
        let category = SeedCategories.make().first { $0.builtInID == .essentials }!
        context.insert(category)
        try context.save()
        context.insert(Override(itemKey: "shampoo", category: category))

        let csv = SettingsStore.exportCSV(overrides: try context.fetch(FetchDescriptor<Override>()))
        XCTAssertEqual(csv.split(separator: "\n").first, "text,category")
        XCTAssertTrue(csv.contains("shampoo"))
    }
}