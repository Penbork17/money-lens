import Foundation

protocol ItemClassifier {
    func classify(_ name: String) -> CategoryID?
    /// Confidence per category, summing to about 1. Classifiers that only
    /// give one answer report it with full confidence.
    func probabilities(_ name: String) -> [CategoryID: Double]
}

extension ItemClassifier {
    func probabilities(_ name: String) -> [CategoryID: Double] {
        classify(name).map { [$0: 1] } ?? [:]
    }
}
