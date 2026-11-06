import XCTest
@testable import MoneyLens

final class MerchantDirectoryTests: XCTestCase {
    private var categories: [MoneyLens.Category] {
        CategoryID.allCases.map { MoneyLens.Category(id: $0.rawValue, name: $0.displayName, isBuiltIn: true) }
    }

    private struct NilClassifier: ItemClassifier {
        func classify(_ name: String) -> CategoryID? { nil }
    }

    // Header lines as printed on the receipts in Fixtures/Receipts.
    func testRecognizesOperatingCompanyNames() {
        XCTAssertEqual(MerchantDirectory.find(in: ["GOLDEN ARCHES DEVELOPMENT CORPORATION",
                                                   "MCDONALDS PUREGOLD MONTALBAN BRANCH"])?.name, "McDonald's")
        XCTAssertEqual(MerchantDirectory.find(in: ["BASAK", "SANFORD MARKETING CORPORATION",
                                                   "SAVEMORE MARKET BASAK #31 JP RIZAL ST"])?.name, "Savemore")
        XCTAssertEqual(MerchantDirectory.find(in: ["SUPERMARKET", "SOUTHMALL", "SUPERVALUE INC."])?.name,
                       "SM Supermarket")
        XCTAssertEqual(MerchantDirectory.find(in: ["PILIPINAS SHELL PETROLEUM CORP"])?.kind, .fuel)
    }

    func testOnlyTheHeaderIsSearched() {
        XCTAssertNil(MerchantDirectory.find(in: ["CORNER STORE", "MANGO SHAKE 85.00", "UNIQLO 1.00"]))
    }

    func testParserUsesTheChainNameAsMerchant() throws {
        let receipt = try RegexReceiptParser().parse(lines: [
            "GOLDEN ARCHES DEVELOPMENT CORPORATION", "1 Sm Reg Coke 30.00", "TOTAL 30.00",
        ])
        XCTAssertEqual(receipt.merchant, "McDonald's")
        XCTAssertEqual(receipt.store?.kind, .restaurant)
    }

    func testRestaurantForcesDiningEvenForGroceryWords() {
        let mcdo = MerchantDirectory.stores.first { $0.name == "McDonald's" }
        let service = ClassifierService(classifier: NilClassifier(), overrides: [],
                                        categories: categories, store: mcdo)
        XCTAssertEqual(service.category(for: "Small Regular Coke")?.builtInID, .dining)
    }

    func testSpecialtyShopBeatsTheModel() {
        struct WrongModel: ItemClassifier {
            func classify(_ name: String) -> CategoryID? { .essentials }
        }
        let uniqlo = MerchantDirectory.stores.first { $0.name == "Uniqlo" }
        let service = ClassifierService(classifier: WrongModel(), overrides: [],
                                        categories: categories, store: uniqlo)
        XCTAssertEqual(service.category(for: "Airism Cotton Crew Neck")?.builtInID, .shopping)
    }

    func testPharmacyIsOnlyAFallback() {
        let mercury = MerchantDirectory.stores.first { $0.name == "Mercury Drug" }
        let service = ClassifierService(classifier: NilClassifier(), overrides: [],
                                        categories: categories, store: mercury)
        XCTAssertEqual(service.category(for: "Safeguard Pure White")?.builtInID, .essentials)
        XCTAssertEqual(service.category(for: "Xyz Unreadable")?.builtInID, .health)
    }
}
