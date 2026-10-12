import XCTest
@testable import MoneyLens

final class ClassifierServiceTests: XCTestCase {
    private struct StubClassifier: ItemClassifier {
        let result: CategoryID?
        func classify(_ name: String) -> CategoryID? { result }
    }

    func testOverrideBeatsClassifier() {
        let essentials = Category(id: CategoryID.essentials.rawValue, name: CategoryID.essentials.displayName)
        let overrides = [Override(itemKey: "shampoo", category: essentials)]
        let service = ClassifierService(classifier: StubClassifier(result: .dining), overrides: overrides)
        XCTAssertEqual(service.category(for: "Shampoo 200ml"), .essentials)
    }

    func testFallsBackToClassifier() {
        let service = ClassifierService(classifier: StubClassifier(result: .hardware), overrides: [])
        XCTAssertEqual(service.category(for: "Hammer"), .hardware)
    }

    func testFallsToOtherWhenClassifierReturnsNil() {
        let service = ClassifierService(classifier: StubClassifier(result: nil), overrides: [])
        XCTAssertEqual(service.category(for: "Mystery Item"), .other)
    }
}
