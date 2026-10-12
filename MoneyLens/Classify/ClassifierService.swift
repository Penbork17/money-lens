import Foundation

struct ClassifierService {
    private let classifier: ItemClassifier
    private let overrides: [Override]

    init(classifier: ItemClassifier, overrides: [Override]) {
        self.classifier = classifier
        self.overrides = overrides
    }

    func category(for name: String) -> CategoryID {
        // Override wins: map the matched Category model to its builtInID (nil falls through).
        if let learned = OverrideStore.resolve(name: name, overrides: overrides)?.builtInID {
            return learned
        }
        return classifier.classify(name) ?? .other
    }
}
