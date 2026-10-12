import CoreML
import Foundation
import NaturalLanguage

final class CoreMLItemClassifier: ItemClassifier {
    private let model: NLModel

    init(model: MLModel) {
        self.model = try! NLModel(mlModel: model)
    }

    static func loadFromBundle() -> CoreMLItemClassifier? {
        guard let url = Bundle.main.url(forResource: "ItemClassifier", withExtension: "mlmodelc"),
              let model = try? MLModel(contentsOf: url) else { return nil }
        return CoreMLItemClassifier(model: model)
    }

    func classify(_ name: String) -> CategoryID? {
        // Below 0.6 the top label is too uncertain to trust; fall back to `other`.
        let hypotheses = model.predictedLabelHypotheses(for: name, maximumCount: 1)
        guard let top = hypotheses.max(by: { $0.value < $1.value }), top.value >= 0.6 else {
            return nil
        }
        return CategoryID(rawValue: top.key)
    }
}
