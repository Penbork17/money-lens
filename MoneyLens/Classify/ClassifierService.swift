import Foundation

struct ClassifierService {
    private let classifier: ItemClassifier
    private let overrides: [Override]
    private let categories: [Category]

    init(classifier: ItemClassifier, overrides: [Override], categories: [Category] = []) {
        self.classifier = classifier
        self.overrides = overrides
        self.categories = categories
    }

    /// Resolves the category for an item name. An explicit override always wins,
    /// including overrides that point at a user-created (non-built-in) category.
    func category(for name: String) -> Category? {
        if let learned = OverrideStore.resolve(name: name, overrides: overrides) {
            return learned
        }
        let id = classifier.classify(name) ?? .other
        return categories.first { $0.builtInID == id }
    }
}
