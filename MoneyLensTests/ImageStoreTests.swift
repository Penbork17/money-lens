import SwiftData
import UIKit
import XCTest
@testable import MoneyLens

final class ImageStoreTests: XCTestCase {
    private var directory: URL!

    private var tempStore: ImageStore { ImageStore(directory: directory) }

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    private func makeImage() -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4)).image { ctx in
            UIColor.red.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
        }
    }

    func testSaveCreatesDirectoryAndReturnsFilename() throws {
        let name = try tempStore.save(makeImage(), filename: "a.jpg")
        XCTAssertEqual(name, "a.jpg")
        XCTAssertTrue(FileManager.default.fileExists(atPath: tempStore.url(for: "a.jpg").path))
    }

    func testLoadReturnsSavedImage() throws {
        try tempStore.save(makeImage(), filename: "a.jpg")
        XCTAssertNotNil(tempStore.load(filename: "a.jpg"))
        XCTAssertNil(tempStore.load(filename: "missing.jpg"))
    }

    func testDeleteRemovesFileAndIsIdempotent() throws {
        try tempStore.save(makeImage(), filename: "a.jpg")
        try tempStore.delete(filename: "a.jpg")
        XCTAssertFalse(FileManager.default.fileExists(atPath: tempStore.url(for: "a.jpg").path))
        XCTAssertNoThrow(try tempStore.delete(filename: "a.jpg"))
    }

    func testRotateDeletesOldestImageFileOnlyAndKeepsReceipt() throws {
        let container = try ModelContainer(
            for: Receipt.self, LineItem.self, Category.self, Override.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = ModelContext(container)
        let item = LineItem(name: "Milk", unitPrice: Decimal(50))

        let old = Receipt(date: .now.addingTimeInterval(-200), total: Decimal(50), currencyCode: "PHP", imageFilename: "old.jpg", lineItems: [item])
        let mid = Receipt(date: .now.addingTimeInterval(-100), total: Decimal(60), currencyCode: "PHP", imageFilename: "mid.jpg")
        let new = Receipt(date: .now, total: Decimal(70), currencyCode: "PHP", imageFilename: "new.jpg")
        [old, mid, new].forEach(context.insert)
        try context.save()

        for receipt in [old, mid, new] {
            try tempStore.save(makeImage(), filename: receipt.imageFilename!)
        }

        try tempStore.rotate(keeping: 2, receipts: [old, mid, new])

        XCTAssertNil(old.imageFilename)
        XCTAssertFalse(FileManager.default.fileExists(atPath: tempStore.url(for: "old.jpg").path))
        XCTAssertEqual(mid.imageFilename, "mid.jpg")
        XCTAssertEqual(new.imageFilename, "new.jpg")
        XCTAssertTrue(FileManager.default.fileExists(atPath: tempStore.url(for: "mid.jpg").path))

        // Receipt/LineItem data and totals survive.
        let receipts = try context.fetch(FetchDescriptor<Receipt>())
        XCTAssertEqual(receipts.count, 3)
        XCTAssertEqual(receipts.map(\.total).reduce(0, +), Decimal(180))
        XCTAssertEqual(try context.fetch(FetchDescriptor<LineItem>()).count, 1)
    }

    func testRotateNoOpWhenKeepingIsZero() throws {
        let receipt = Receipt(date: .now, currencyCode: "PHP", imageFilename: "keep.jpg")
        try tempStore.save(makeImage(), filename: "keep.jpg")

        try tempStore.rotate(keeping: 0, receipts: [receipt])

        XCTAssertEqual(receipt.imageFilename, "keep.jpg")
        XCTAssertTrue(FileManager.default.fileExists(atPath: tempStore.url(for: "keep.jpg").path))
    }
}
