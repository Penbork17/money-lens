import XCTest
import SwiftData
@testable import MoneyLens

final class ItemKeyTests: XCTestCase {
    func testNormalizeLowercasesStripsSizesAndPunct() {
        XCTAssertEqual(ItemKey.normalize("Shampoo 200ml!"), "shampoo")
    }

    func testNormalizeCollapsesWhitespace() {
        XCTAssertEqual(ItemKey.normalize("Rice  5kg"), "rice")
    }

    func testNormalizeStripsPluralPcToken() {
        XCTAssertEqual(ItemKey.normalize("Eggs 12pcs"), "eggs")
    }

    func testResolveMatchesDifferentSizes() {
        let essentials = Category(id: CategoryID.essentials.rawValue, name: CategoryID.essentials.displayName)
        let overrides = [Override(itemKey: "shampoo", category: essentials)]
        XCTAssertIdentical(OverrideStore.resolve(name: "shampoo 400ml", overrides: overrides), essentials)
    }

    func testResolveReturnsNilWhenAbsent() {
        XCTAssertNil(OverrideStore.resolve(name: "unknown item", overrides: []))
    }

    func testRecordUpsertsSingleOverridePerKey() throws {
        let container = try ModelContainer(
            for: Receipt.self, LineItem.self, Category.self, Override.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = ModelContext(container)
        let essentials = Category(id: CategoryID.essentials.rawValue, name: CategoryID.essentials.displayName)
        let household = Category(id: CategoryID.household.rawValue, name: CategoryID.household.displayName)
        context.insert(essentials)
        context.insert(household)

        OverrideStore.record(name: "Shampoo 200ml", category: essentials, into: context)
        OverrideStore.record(name: "shampoo 400ml", category: household, into: context)

        let all = try context.fetch(FetchDescriptor<Override>())
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(all.first?.itemKey, "shampoo")
        XCTAssertIdentical(all.first?.category, household)
    }
}
