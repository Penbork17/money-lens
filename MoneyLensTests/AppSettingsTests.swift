import XCTest
@testable import MoneyLens

final class AppSettingsTests: XCTestCase {
    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: "defaultCurrencyCode")
        UserDefaults.standard.removeObject(forKey: "hasOnboarded")
        UserDefaults.standard.removeObject(forKey: "historyCap")
    }
    
    func testDefaultCurrencyIsPHP() {
        XCTAssertEqual(AppSettings.shared.defaultCurrencyCode, "PHP")
    }
}
