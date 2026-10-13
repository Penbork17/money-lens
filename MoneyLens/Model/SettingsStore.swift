import Foundation
import SwiftData

enum SettingsStore {
    static func exportCSV(overrides: [Override]) -> String {
        let rows = overrides.map { "\"\($0.itemKey)\",\"\($0.category?.name ?? "")\"" }
        return (["text,category"] + rows).joined(separator: "\n")
    }

    @discardableResult
    static func addCategory(name: String, into context: ModelContext) -> Category? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let existing = (try? context.fetch(FetchDescriptor<Category>())) ?? []
        let nextOrder = (existing.compactMap(\.order).max() ?? -1) + 1
        let category = Category(id: "custom-\(UUID().uuidString)", name: trimmed, isBuiltIn: false, order: nextOrder)
        context.insert(category)
        return category
    }

    static func deleteCategory(_ category: Category, into context: ModelContext) {
        guard category.builtInID != .other else { return }
        guard let other = (try? context.fetch(
            FetchDescriptor<Category>(predicate: #Predicate { $0.id == "other" })
        ))?.first else { return }
        for item in category.lineItems { item.category = other }
        for receipt in category.receipts { receipt.receiptCategory = other }
        for override in category.overrides { override.category = other }
        context.delete(category)
    }
}