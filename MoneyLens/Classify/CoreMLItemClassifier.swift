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
        // The model is trained on ItemKey.normalize output of decoded receipt
        // text (Training/expand_variants.py mirrors the parser); feed it the
        // same form. Below 0.5 confidence the answer is dropped so a weak guess
        // falls through to "Other" rather than a confidently wrong category;
        // Training/train_classifier.swift scores candidates with this cut-off.
        let key = ItemKey.normalize(name)
        guard !key.isEmpty else { return nil }
        let hypotheses = model.predictedLabelHypotheses(for: key, maximumCount: 1)
        guard let top = hypotheses.max(by: { $0.value < $1.value }), top.value >= 0.5 else {
            return nil
        }
        return CategoryID(rawValue: top.key)
    }

    func probabilities(_ name: String) -> [CategoryID: Double] {
        let key = ItemKey.normalize(name)
        guard !key.isEmpty else { return [:] }
        var result: [CategoryID: Double] = [:]
        for (label, p) in model.predictedLabelHypotheses(for: key, maximumCount: CategoryID.allCases.count) {
            if let id = CategoryID(rawValue: label) { result[id] = p }
        }
        return result
    }
}
