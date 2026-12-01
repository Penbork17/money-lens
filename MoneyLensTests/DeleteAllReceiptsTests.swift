import SwiftData
import UIKit
import XCTest
@testable import MoneyLens

/// "Delete all receipts" in Settings: receipts, items and photos go; what the
/// app learned stays.
@MainActor
final class DeleteAllReceiptsTests: XCTestCase {
    func testDeletesReceiptsButKeepsWhatWasLearned() throws {
        let container = try ModelContainer(for: Receipt.self, LineItem.self, MoneyLens.Category.self, Override.self,
                                           LearnedStore.self, Budget.self, TrainingExample.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let images = ImageStore(directory: directory)
        let photo = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4)).image { _ in }
        try images.save(photo, filename: "r1.jpg")

        let groceries = MoneyLens.Category(id: "groceries", name: "Groceries", isBuiltIn: true)
        let produce = MoneyLens.Category(id: "produce", name: "Fresh Market", isBuiltIn: true)
        context.insert(groceries)
        context.insert(produce)
        func item(_ name: String) -> LineItem {
            LineItem(name: name, unitPrice: 40, category: produce, printedName: name)
        }
        let first = Receipt(merchant: "Puregold", total: 80, currencyCode: "PHP", imageFilename: "r1.jpg",
                            lineItems: [item("CENTURY TUNA ADOBO"), item("CENTURY TUNA AFRITAD")])
        let second = Receipt(merchant: "Puregold", total: 40, currencyCode: "PHP", lineItems: [item("CENTURY TUNA HOT")])
        context.insert(first)
        context.insert(second)
        // You corrected both flavours to Groceries.
        context.insert(Override(itemKey: ItemKey.normalize("CENTURY TUNA ADOBO"), category: groceries))
        context.insert(Override(itemKey: ItemKey.normalize("CENTURY TUNA AFRITAD"), category: groceries))
        context.insert(Budget(key: Budget.overallKey, amount: 5000))
        try context.save()

        let deleted = SettingsStore.deleteAllReceipts(into: context, imageStore: images)

        XCTAssertEqual(deleted, 2)
        XCTAssertTrue(try context.fetch(FetchDescriptor<Receipt>()).isEmpty)
        XCTAssertTrue(try context.fetch(FetchDescriptor<LineItem>()).isEmpty, "items go with their receipts")
        XCTAssertFalse(FileManager.default.fileExists(atPath: images.url(for: "r1.jpg").path), "photos are deleted")
        XCTAssertEqual(try context.fetch(FetchDescriptor<Override>()).count, 2, "your fixes are kept")
        XCTAssertEqual(try context.fetch(FetchDescriptor<Budget>()).count, 1, "budgets are kept")
        XCTAssertEqual(try context.fetch(FetchDescriptor<MoneyLens.Category>()).count, 2, "categories are kept")

        // The personal model still knows Century Tuna is Groceries.
        let archived = try context.fetch(FetchDescriptor<TrainingExample>())
        XCTAssertEqual(archived.count, 3)
        let model = PersonalClassifier(receipts: [], overrides: try context.fetch(FetchDescriptor<Override>()),
                                       archived: archived)
        XCTAssertEqual(model.predict("CENTURY TUNA CALDERETA", storeKind: nil, storeKey: "puregold")?.category,
                       "groceries")
    }
}
