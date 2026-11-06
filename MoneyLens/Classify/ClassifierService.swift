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

    /// Where a category came from.
    enum Source: Equatable {
        case learned, store, keyword, specialty, model, storeGuess, unknown
    }

    struct Resolution {
        let category: Category?
        let source: Source
        /// A better name the user taught for this printed item, if any.
        let displayName: String?

        /// The app only guessed: flag the item for the "Needs a look" inbox.
        var needsReview: Bool { source == .storeGuess || source == .unknown }
    }

    /// Resolves an item, in priority order:
    /// 1. what the user taught (override) — always wins;
    /// 2. a store whose every purchase is one category (restaurant → dining,
    ///    fuel station → transport, telco/utility → bills);
    /// 3. the curated keyword map;
    /// 4. a specialty shop's category (Uniqlo → clothing, Pet Express → pets);
    /// 5. the trained model;
    /// 6. the store's likely category (a pharmacy line → health) — a guess;
    /// 7. `other` — unknown.
    func resolve(_ name: String) -> Resolution {
        let learned = OverrideStore.match(name: name, overrides: overrides)
        if let category = learned?.category {
            return Resolution(category: category, source: .learned, displayName: learned?.displayName)
        }
        let rename = learned?.displayName
        let lookup = rename ?? name
        func result(_ id: CategoryID, _ source: Source) -> Resolution {
            Resolution(category: builtIn(id), source: source, displayName: rename)
        }
        if let id = store?.forced { return result(id, .store) }
        if let id = KeywordItemClassifier.classify(lookup) { return result(id, .keyword) }
        if let id = store?.specialty { return result(id, .specialty) }
        if let id = classifier.classify(lookup) { return result(id, .model) }
        if let id = store?.fallback { return result(id, .storeGuess) }
        return result(.other, .unknown)
    }

    func category(for name: String) -> Category? {
        resolve(name).category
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
