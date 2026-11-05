import XCTest

final class ScanFlowUITests: XCTestCase {
    func testImportPhotoFromLibraryReachesReview() {
        let app = XCUIApplication()
        app.launch()

        let captureTab = app.tabBars.buttons["Capture"]
        XCTAssertTrue(captureTab.waitForExistence(timeout: 10), "Capture tab missing")
        captureTab.tap()

        let importButton = app.buttons["Import from Library"]
        XCTAssertTrue(importButton.waitForExistence(timeout: 5), "Import button missing")
        importButton.tap()

        let photo = app.images.matching(identifier: "PXGGridLayout-Info").firstMatch
        XCTAssertTrue(photo.waitForExistence(timeout: 10), "Photo picker did not appear")
        photo.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()

        let reviewTitle = app.navigationBars["Review"]
        XCTAssertTrue(reviewTitle.waitForExistence(timeout: 30), "Did not reach Review screen")

        let merchantField = app.textFields["Merchant"]
        XCTAssertTrue(merchantField.waitForExistence(timeout: 5), "Merchant field missing")
        XCTAssertEqual(merchantField.value as? String, "MCDONALD'S")

        let totalField = app.textFields["Total"]
        XCTAssertEqual(totalField.value as? String, "319.2")
    }
}
