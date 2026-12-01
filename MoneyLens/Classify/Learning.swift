import Foundation
import SwiftData

/// Everything the user teaches the app goes through here, so Review, the
/// "Needs a look" inbox and Settings stay consistent.
enum Learning {
    /// The user picked a category for an item: remember it for this printed
    /// name and clear the item's "needs a look" flag.
    static func teachCategory(_ category: Category, for item: LineItem, into context: ModelContext) {
        item.category = category
        item.needsReview = false
        guard !item.learningName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        OverrideStore.record(name: item.learningName, category: category, into: context)
    }

    /// The user confirmed the app's guess is right — its category and, if
    /// the name was a best guess, the name too.
    static func confirm(_ item: LineItem, into context: ModelContext) {
        item.needsReview = false
        if item.nameIsGuess {
            item.nameIsGuess = false
            item.autoName = nil
            if let printed = item.printedName {
                OverrideStore.recordRename(printed: printed, displayName: item.name,
                                           category: item.category, into: context)
            }
        }
        if let category = item.category {
            OverrideStore.record(name: item.learningName, category: category, into: context)
        }
    }

    /// The user picked one of the suggested names in Review. It counts as
    /// their rename (remembered on save), and the category follows the new
    /// name unless they already chose one for this item.
    static func chooseName(_ name: String, for item: LineItem, into context: ModelContext) {
        item.name = name
        item.nameIsGuess = false
        item.autoName = nil
        let overrides = (try? context.fetch(FetchDescriptor<Override>())) ?? []
        guard OverrideStore.match(name: item.learningName, overrides: overrides)?.category == nil else {
            item.needsReview = false
            return
        }
        let categories = (try? context.fetch(FetchDescriptor<Category>())) ?? []
        let learned = ((try? context.fetch(FetchDescriptor<LearnedStore>())) ?? []).map(\.merchant)
        let merchant = item.receipt?.merchant
        let store = merchant.flatMap { MerchantDirectory.find(name: $0, learned: learned) }
        let service = ClassifierService(classifier: CoreMLItemClassifier.loadFromBundle() ?? FallbackItemClassifier(),
                                        overrides: overrides, categories: categories,
                                        store: store, merchant: merchant, personal: personalModel(context, overrides))
        let resolved = service.resolve(name)
        item.category = resolved.category
        item.needsReview = resolved.source == .storeGuess || resolved.source == .unknown
    }

    /// Remembers every item the user renamed on this receipt, so the next
    /// receipt that prints the same text shows the better name.
    static func commitRenames(in receipt: Receipt, into context: ModelContext) {
        for item in receipt.lineItems {
            guard let printed = item.printedName,
                  ItemKey.normalize(item.name) != ItemKey.normalize(printed),
                  // The app's own pick isn't a correction; a best guess is
                  // learned only once the user confirms it.
                  item.autoName.map({ ItemKey.normalize($0) != ItemKey.normalize(item.name) }) ?? true,
                  !item.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { continue }
            OverrideStore.recordRename(printed: printed, displayName: item.name,
                                       category: item.category, into: context)
        }
    }

    /// The user told us what kind of store an unknown merchant is. Remember
    /// it, and re-sort this receipt's items with the new knowledge (items the
    /// user already corrected keep their category).
    static func teachStore(kind: Merchant.Kind, for receipt: Receipt, into context: ModelContext) {
        let name = receipt.merchant.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = ItemKey.normalize(name)
        guard !key.isEmpty else { return }

        let existing = (try? context.fetch(FetchDescriptor<LearnedStore>(predicate: #Predicate { $0.key == key }))) ?? []
        let learned: LearnedStore
        if let match = existing.first {
            match.kindRaw = kind.rawValue
            match.name = name
            learned = match
        } else {
            learned = LearnedStore(key: key, name: name, kind: kind)
            context.insert(learned)
        }
        receipt.storeKind = kind.rawValue

        let overrides = (try? context.fetch(FetchDescriptor<Override>())) ?? []
        let categories = (try? context.fetch(FetchDescriptor<Category>())) ?? []
        let service = ClassifierService(classifier: CoreMLItemClassifier.loadFromBundle() ?? FallbackItemClassifier(),
                                        overrides: overrides, categories: categories, store: learned.merchant,
                                        personal: personalModel(context, overrides))
        for item in receipt.lineItems where OverrideStore.match(name: item.learningName, overrides: overrides)?.category == nil {
            let resolved = service.resolve(item.learningName)
            item.category = resolved.category
            item.needsReview = resolved.needsReview
        }
        if receipt.lineItems.isEmpty {
            receipt.receiptCategory = service.receiptCategory(merchant: name)
        }
    }

    /// The on-phone model, trained on every saved receipt.
    static func personalModel(_ context: ModelContext, _ overrides: [Override]) -> PersonalClassifier {
        PersonalClassifier(receipts: (try? context.fetch(FetchDescriptor<Receipt>())) ?? [],
                           overrides: overrides,
                           archived: (try? context.fetch(FetchDescriptor<TrainingExample>())) ?? [])
    }

    /// Whether the receipt's store is one the app knows (built-in or learned).
    static func isKnownStore(_ receipt: Receipt, learned: [LearnedStore]) -> Bool {
        receipt.storeKind != nil
            || MerchantDirectory.find(name: receipt.merchant, learned: learned.map(\.merchant)) != nil
    }
}
