import XCTest
@testable import MoneyLens

final class ClassifierServiceTests: XCTestCase {
    private struct StubClassifier: ItemClassifier {
        let result: CategoryID?
        func classify(_ name: String) -> CategoryID? { result }
    }

    private func builtInCategories() -> [MoneyLens.Category] {
        CategoryID.allCases.map { Category(id: $0.rawValue, name: $0.displayName, isBuiltIn: true) }
    }

    func testOverrideBeatsClassifier() {
        let categories = builtInCategories()
        let essentials = categories.first { $0.builtInID == .essentials }!
        let overrides = [Override(itemKey: "shampoo", category: essentials)]
        let service = ClassifierService(classifier: StubClassifier(result: .dining), overrides: overrides, categories: categories)
        XCTAssertEqual(service.category(for: "Shampoo 200ml")?.builtInID, .essentials)
    }

    func testOverrideToCustomCategoryBeatsClassifier() {
        let categories = builtInCategories()
        let custom = Category(id: "custom-pets", name: "Pets", isBuiltIn: false)
        let overrides = [Override(itemKey: "cat food", category: custom)]
        let service = ClassifierService(classifier: StubClassifier(result: .groceries), overrides: overrides, categories: categories)
        XCTAssertEqual(service.category(for: "Cat Food 1kg")?.id, "custom-pets")
    }

    func testFallsBackToClassifier() {
        let service = ClassifierService(classifier: StubClassifier(result: .hardware), overrides: [], categories: builtInCategories())
        XCTAssertEqual(service.category(for: "Hammer")?.builtInID, .hardware)
    }

    func testFallsToOtherWhenClassifierReturnsNil() {
        let service = ClassifierService(classifier: StubClassifier(result: nil), overrides: [], categories: builtInCategories())
        XCTAssertEqual(service.category(for: "Mystery Item")?.builtInID, .other)
    }
}
