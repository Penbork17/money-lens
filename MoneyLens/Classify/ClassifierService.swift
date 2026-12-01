import Foundation

struct ClassifierService {
    private let classifier: ItemClassifier
    private let overrides: [Override]
    private let categories: [Category]
    private let store: Merchant?
    private let merchant: String?
    private let names: NameChooser
    private let personal: PersonalClassifier

    /// - Parameters:
    ///   - merchant: the receipt's store name as saved, used to find past
    ///     purchases from the same store; defaults to the directory name.
    ///   - names: picks the display name; pass a chooser with the user's
    ///     purchase history to reuse past names.
    ///   - personal: the model trained on the phone from your saved receipts.
    init(classifier: ItemClassifier, overrides: [Override], categories: [Category] = [],
         store: Merchant? = nil, merchant: String? = nil, names: NameChooser = NameChooser(),
         personal: PersonalClassifier = .empty) {
        self.personal = personal
        self.classifier = classifier
        self.overrides = overrides
        self.categories = categories
        self.store = store
        self.merchant = merchant ?? store?.name
        self.names = names
    }

    /// Where a category came from.
    enum Source: Equatable {
        case learned, store, history, personal, catalog, keyword, specialty, model, storeGuess, unknown
    }

    struct Resolution {
        let category: Category?
        let source: Source
        /// The name to show when it differs from the decoded text: a rename
        /// the user taught, a past purchase's name, or a catalog product.
        let displayName: String?
        var nameSource: NameChooser.Source = .printed
        /// The name is the app's best guess at what the receipt meant.
        var nameIsGuess = false
        /// Other names the user can pick from in Review.
        var suggestions: [String] = []

        /// The app only guessed: flag the item for the "Needs a look" inbox.
        var needsReview: Bool { source == .storeGuess || source == .unknown || nameIsGuess }
    }

    /// Resolves an item. The name comes first (see `NameChooser`); the
    /// category is then decided in priority order:
    /// 1. what the user taught (override) — always wins;
    /// 2. a store whose every purchase is one category (restaurant → dining,
    ///    fuel station → transport, telco/utility → bills);
    /// 3. what this item was the last time you bought it here;
    /// 3b. the personal model trained on your saved receipts (`PersonalClassifier`);
    /// 4. the catalog product's category, when the name match is confident;
    /// 5. medicine: a drug strength or dosage form (`looksLikeMedicine`);
    /// 6. the curated keyword map;
    /// 7. a specialty shop's category (Uniqlo → clothing, Pet Express → pets);
    /// 8. the trained model;
    /// 9. the store's likely category (a pharmacy line → health) — a guess;
    /// 10. `other` — unknown.
    ///
    /// - Parameters:
    ///   - name: the decoded line, which learned corrections are keyed on.
    ///   - printed: the line exactly as printed, before decoding.
    func resolve(_ name: String, printed: String? = nil, unitPrice: Decimal? = nil) -> Resolution {
        let learned = OverrideStore.match(name: name, overrides: overrides)
        if let category = learned?.category {
            return Resolution(category: category, source: .learned, displayName: learned?.displayName,
                              nameSource: learned?.displayName == nil ? .printed : .learned)
        }

        let choice: NameChooser.Choice
        if let rename = learned?.displayName {
            choice = .init(name: rename, source: .learned, isGuess: false, category: nil,
                           catalogCategory: nil, suggestions: [])
        } else {
            choice = names.choose(decoded: name, printed: printed, store: merchant, unitPrice: unitPrice)
        }
        let lookup = choice.name
        func result(_ category: Category?, _ source: Source) -> Resolution {
            Resolution(category: category, source: source,
                       displayName: choice.source == .printed ? nil : choice.name,
                       nameSource: choice.source, nameIsGuess: choice.isGuess,
                       suggestions: choice.suggestions)
        }
        if let id = store?.forced { return result(builtIn(id), .store) }
        if let category = choice.category { return result(category, .history) }
        // What your own receipts taught the on-phone model.
        if let guess = personal.predict(lookup + " " + (printed ?? name), storeKind: store?.kind.rawValue,
                                        storeKey: merchant.map(ItemKey.normalize)),
           let category = categories.first(where: { $0.id == guess.category }) {
            return result(category, .personal)
        }
        if let id = choice.catalogCategory { return result(builtIn(id), .catalog) }

        if Self.looksLikeMedicine(printed ?? name, decoded: lookup, store: store?.kind) {
            return result(builtIn(.health), .keyword)
        }

        // The model's answer, weighed by what this kind of store sells.
        let model = StorePrior.apply(classifier.probabilities(lookup), kind: store?.kind)
            .max { $0.value < $1.value }
        if let keyword = KeywordItemClassifier.match(lookup) {
            // A lone word ("pork" in "Hunts Pork Beans") gives way to a
            // confident model that reads the whole line differently.
            if keyword.strength == .word, let model, model.key != keyword.category,
               model.value >= Self.modelOverridesWord {
                return result(builtIn(model.key), .model)
            }
            return result(builtIn(keyword.category), .keyword)
        }
        if let id = store?.specialty { return result(builtIn(id), .specialty) }
        if let model, model.value >= Self.modelThreshold { return result(builtIn(model.key), .model) }
        if let id = store?.fallback { return result(builtIn(id), .storeGuess) }
        return result(builtIn(.other), .unknown)
    }

    /// Medicine is printed with a strength ("FUNZELA TAB 50MG", "CATAPRES
    /// 75MCG") or a dosage form ("CONZACE CAP", "BRECCORT NEB"). A strength in
    /// mg, mcg or IU is medicine or a supplement anywhere; a dosage form alone
    /// counts unless the shop sells things a "cap" could be (clothes, toys).
    static func looksLikeMedicine(_ printed: String, decoded: String, store: Merchant.Kind?) -> Bool {
        let text = printed + " " + decoded
        let range = NSRange(text.startIndex..., in: text)
        if strengthRegex.firstMatch(in: text, range: range) != nil { return true }
        let nonMedicalShops: Set<Merchant.Kind> = [.clothing, .department, .toys, .hardware, .appliance, .bookstore, .pets, .restaurant]
        if let store, nonMedicalShops.contains(store) { return false }
        return dosageFormRegex.firstMatch(in: text, range: range) != nil
    }

    private static let strengthRegex = try! NSRegularExpression(
        pattern: #"\d\s*(?:mg|mcg|µg|iu)(?![a-z])"#, options: .caseInsensitive)
    private static let dosageFormRegex = try! NSRegularExpression(
        pattern: #"(?<![a-z])(?:tabs?|tablets?|caps?|capsules?|inj|injection|nebs?|nebules?|susp|suspension|ampules?|vials?|syr\s+disp)(?![a-z])"#,
        options: .caseInsensitive)

    /// Below this the model's answer is dropped (as CoreMLItemClassifier does).
    static let modelThreshold = 0.5
    /// The model must be this sure to overrule a single-word keyword.
    static let modelOverridesWord = 0.7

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
