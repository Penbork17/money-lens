import CoreML
import XCTest
@testable import MoneyLens

final class CoreMLItemClassifierTests: XCTestCase {
    func testKnownMappingFromBundle() throws {
        guard let url = Bundle.main.url(forResource: "ItemClassifier", withExtension: "mlmodelc") else {
            throw XCTSkip("ItemClassifier.mlmodelc not reachable from the test bundle")
        }
        let classifier = CoreMLItemClassifier(model: try MLModel(contentsOf: url))
        XCTAssertEqual(classifier.classify("SHAMPOO HEAD&SHOULDERS 200ML"), .essentials)
        XCTAssertEqual(classifier.classify("CEMENT 40KG"), .hardware)
        XCTAssertNil(classifier.classify("XX 123"))
    }
}
