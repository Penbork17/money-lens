import Foundation
import SwiftData

enum OverrideStore {
    static func match(name: String, overrides: [Override]) -> Override? {
        let key = ItemKey.normalize(name)
        guard !key.isEmpty else { return nil }
        return overrides.first { $0.itemKey == key }
    }

    static func resolve(name: String, overrides: [Override]) -> Category? {
        match(name: name, overrides: overrides)?.category
    }

    /// Remembers the category for an item (keeps any learned name).
    static func record(name: String, category: Category, into context: ModelContext) {
        upsert(name: name, into: context) { $0.category = category }
    }

    /// Remembers a better name for a printed item, and its category.
    /// Renaming back to the printed name forgets the rename.
    static func recordRename(printed: String, displayName: String, category: Category?,
                             into context: ModelContext) {
        let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let same = ItemKey.normalize(trimmed) == ItemKey.normalize(printed)
        upsert(name: printed, into: context) { override in
            override.displayName = same ? nil : trimmed
            if let category { override.category = category }
        }
    }

    private static func upsert(name: String, into context: ModelContext, _ apply: (Override) -> Void) {
        let key = ItemKey.normalize(name)
        guard !key.isEmpty,
              let existing = try? context.fetch(FetchDescriptor<Override>(predicate: #Predicate { $0.itemKey == key }))
        else { return }
        if let match = existing.first {
            apply(match)
        } else {
            let override = Override(itemKey: key)
            apply(override)
            context.insert(override)
        }
    }
}
