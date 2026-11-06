import Foundation

struct ClassifierService {
    private let classifier: ItemClassifier
    private let overrides: [Override]
    private let categories: [Category]
    private let store: Merchant?

    init(classifier: ItemClassifier, overrides: [Override], categories: [Category] = [], store: Merchant? = nil) {
        self.classifier = classifier
        self.overrides = overrides
        self.categories = categories
        self.store = store
    }

    /// Resolves the category for an item name, in priority order:
    /// 1. the user's own correction (override) — always wins;
    /// 2. a store whose every purchase is one category (restaurant → dining,
    ///    fuel station → transport, telco/utility → bills);
    /// 3. the curated keyword map;
    /// 4. a specialty shop's category (Uniqlo → clothing, Pet Express → pets);
    /// 5. the trained model;
    /// 6. the store's likely category (a pharmacy line → health);
    /// 7. `other`.
    func category(for name: String) -> Category? {
        if let learned = OverrideStore.resolve(name: name, overrides: overrides) {
            return learned
        }
        let id = store?.forced
            ?? KeywordItemClassifier.classify(name)
            ?? store?.specialty
            ?? classifier.classify(name)
            ?? store?.fallback
            ?? .other
        return builtIn(id)
    }

    /// Category for a receipt with no readable items: the store's, else the
    /// merchant name classified like an item.
    func receiptCategory(merchant: String?) -> Category? {
        if let id = store?.fallback { return builtIn(id) }
        return merchant.flatMap { category(for: $0) }
    }

    private func builtIn(_ id: CategoryID) -> Category? {
        categories.first { $0.builtInID == id }
    }
}
