import Foundation

/// A classifier trained on the phone from your own receipts, rebuilt from
/// what you saved every time a receipt is read, so it always reflects your
/// latest fixes.
///
/// The bundled CoreML model can't be retrained on an iPhone (CreateML text
/// classifiers only train on a Mac), and an exact learned rename only helps
/// when the same text is printed again. This model learns from the *words*:
/// fix "CENTURY TUNA ADOBO" to Groceries and "CENTURY TUNA AFRITADA" follows,
/// at that store and anywhere else.
///
/// It is a multinomial naive Bayes over the item's words plus the store
/// (its kind and its name), trained on every saved item whose category is
/// settled. Items you corrected count three times as much as ones you saved
/// as the app guessed. It only answers when it is sure and has seen the
/// evidence more than once, so a single odd purchase can't take over.
struct PersonalClassifier {
    struct Example {
        let text: String
        let storeKind: String?
        let storeKey: String?
        let category: String
        /// You changed the category or name yourself.
        let corrected: Bool
    }

    struct Prediction {
        /// `Category.id`: built-in or one you added.
        let category: String
        let confidence: Double
    }

    /// How sure it must be to answer.
    static let minimumConfidence = 0.75
    /// Weighted examples behind the answer's words, at least.
    static let minimumEvidence = 2.0
    /// A correction outweighs a saved guess.
    static let correctionWeight = 3.0
    /// Additive smoothing: small, because the data is your own and small.
    static let smoothing = 0.5

    private var wordCounts: [String: [String: Double]] = [:]
    private var totalWords: [String: Double] = [:]
    private var classCounts: [String: Double] = [:]
    private var vocabulary: Set<String> = []
    private(set) var exampleCount = 0

    static let empty = PersonalClassifier(examples: [])

    init(examples: [Example]) {
        for example in examples {
            let weight = example.corrected ? Self.correctionWeight : 1
            let features = Self.features(example.text, storeKind: example.storeKind, storeKey: example.storeKey)
            guard !features.words.isEmpty else { continue }
            exampleCount += 1
            classCounts[example.category, default: 0] += weight
            for feature in features.all {
                wordCounts[example.category, default: [:]][feature, default: 0] += weight
                totalWords[example.category, default: 0] += weight
                vocabulary.insert(feature)
            }
        }
    }

    /// Trains on saved receipts plus what was kept from receipts you
    /// deleted (`archived`). What you taught (`overrides`) is the label for
    /// every copy of that item, so a correction also relabels examples
    /// learned before it.
    init(receipts: [Receipt], overrides: [Override], archived: [TrainingExample] = []) {
        let taught = Self.taught(overrides)
        let kept = archived.map { example in
            Example(text: example.text, storeKind: example.storeKind, storeKey: example.storeKey,
                    category: taught[example.itemKey] ?? example.categoryID,
                    corrected: example.corrected || taught[example.itemKey] != nil)
        }
        self.init(examples: kept + Self.examples(from: receipts, overrides: overrides).map(\.example))
    }

    /// Learning examples from saved receipts, each with its item key.
    static func examples(from receipts: [Receipt], overrides: [Override]) -> [(itemKey: String, example: Example)] {
        let taught = taught(overrides)
        return receipts.flatMap { receipt in
            receipt.lineItems.compactMap { item -> (String, Example)? in
                let key = ItemKey.normalize(item.learningName)
                let renamed = item.printedName.map { ItemKey.normalize($0) != ItemKey.normalize(item.name) } ?? false
                guard let id = taught[key] ?? (item.needsReview ? nil : item.category?.id) else { return nil }
                return (key, Example(text: item.learningName + " " + item.name, storeKind: receipt.storeKind,
                                     storeKey: ItemKey.normalize(receipt.merchant), category: id,
                                     corrected: taught[key] != nil || renamed))
            }
        }
    }

    private static func taught(_ overrides: [Override]) -> [String: String] {
        var taught: [String: String] = [:]
        for override in overrides { if let id = override.category?.id { taught[override.itemKey] = id } }
        return taught
    }

    func predict(_ text: String, storeKind: String?, storeKey: String?) -> Prediction? {
        let features = Self.features(text, storeKind: storeKind, storeKey: storeKey)
        // The item's own words must be known: the store alone says too little.
        let knownWords = features.words.filter(vocabulary.contains)
        guard !knownWords.isEmpty, classCounts.count >= 1 else { return nil }

        let total = classCounts.values.reduce(0, +)
        let v = Double(vocabulary.count)
        var logScores: [String: Double] = [:]
        for (category, count) in classCounts {
            var score = log(count / total)
            let counts = wordCounts[category] ?? [:]
            let denominator = (totalWords[category] ?? 0) + v * Self.smoothing
            for feature in features.all where vocabulary.contains(feature) {
                score += log(((counts[feature] ?? 0) + Self.smoothing) / denominator)
            }
            logScores[category] = score
        }
        guard let best = logScores.max(by: { $0.value < $1.value }) else { return nil }
        let normalizer = logScores.values.reduce(0) { $0 + exp($1 - best.value) }
        let confidence = 1 / normalizer
        // With one category learned there is nothing to compare against: ask
        // that the words were seen in it often enough instead.
        let evidence = knownWords.map { wordCounts[best.key]?[$0] ?? 0 }.max() ?? 0
        guard confidence >= Self.minimumConfidence, evidence >= Self.minimumEvidence else { return nil }
        return Prediction(category: best.key, confidence: confidence)
    }

    /// Words of the item (letters only, sizes dropped), then the store.
    static func features(_ text: String, storeKind: String?, storeKey: String?) -> (words: [String], all: [String]) {
        let words = Array(Set(ItemKey.normalize(text).split(separator: " ").map(String.init).filter { $0.count >= 2 }))
        var all = words
        if let storeKind { all.append("store-kind:" + storeKind) }
        if let storeKey, !storeKey.isEmpty { all.append("store:" + storeKey) }
        return (words, all)
    }
}
