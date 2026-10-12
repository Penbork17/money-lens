import Foundation
import SwiftData

enum OverrideStore {
    static func resolve(name: String, overrides: [Override]) -> Category? {
        let key = ItemKey.normalize(name)
        return overrides.first { $0.itemKey == key }?.category
    }

    static func record(name: String, category: Category, into context: ModelContext) {
        let key = ItemKey.normalize(name)
        guard let existing = try? context.fetch(
            FetchDescriptor<Override>(predicate: #Predicate { $0.itemKey == key })
        ) else { return }
        if let match = existing.first {
            match.category = category
        } else {
            context.insert(Override(itemKey: key, category: category))
        }
    }
}
