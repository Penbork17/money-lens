import Foundation
import SwiftData

enum SettingsStore {
    static func exportCSV(overrides: [Override]) -> String {
        let rows = overrides.map { "\"\($0.itemKey)\",\"\($0.category?.name ?? "")\"" }
        return (["text,category"] + rows).joined(separator: "\n")
    }

    /// Every receipt as a spreadsheet: one row per item (one row for a
    /// receipt without items), oldest first. Opens in Excel, Numbers and
    /// Google Sheets.
    static func exportReceiptsCSV(_ receipts: [Receipt]) -> String {
        let header = ["Date", "Store", "Item", "Quantity", "Unit price", "Amount",
                      "Category", "Receipt total", "Currency"]
        let dateFormat = Date.ISO8601FormatStyle().year().month().day()
        func number(_ value: Decimal) -> String { NSDecimalNumber(decimal: value).stringValue }

        var rows = [header.map(csvField).joined(separator: ",")]
        for receipt in receipts.sorted(by: { $0.date < $1.date }) {
            let date = receipt.date.formatted(dateFormat)
            let total = number(receipt.total)
            if receipt.lineItems.isEmpty {
                rows.append([date, receipt.merchant, "", "", "", total,
                             receipt.receiptCategory?.name ?? "", total, receipt.currencyCode]
                    .map(csvField).joined(separator: ","))
            }
            for item in receipt.lineItems {
                rows.append([date, receipt.merchant, item.name, number(item.quantity), number(item.unitPrice),
                             number(item.lineTotal), item.category?.name ?? "", total, receipt.currencyCode]
                    .map(csvField).joined(separator: ","))
            }
        }
        return rows.joined(separator: "\n") + "\n"
    }

    /// RFC 4180 quoting, plus a leading apostrophe on text that a
    /// spreadsheet would otherwise run as a formula.
    static func csvField(_ value: String) -> String {
        var text = value
        if let first = text.first, "=+-@".contains(first), Decimal(string: text) == nil {
            text = "'" + text
        }
        guard text.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" || $0 == "\r" }) else { return text }
        return "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    /// Deletes every receipt, its items and its photo, and starts the totals
    /// from zero. What the app learned is kept: your corrections and renames,
    /// the stores you taught, and everything the personal model learned from
    /// these receipts (saved as `TrainingExample`s first). Categories and
    /// budgets are settings and stay too. Returns how many receipts went.
    @discardableResult
    static func deleteAllReceipts(into context: ModelContext, imageStore: ImageStore = ImageStore()) -> Int {
        let receipts = (try? context.fetch(FetchDescriptor<Receipt>())) ?? []
        let overrides = (try? context.fetch(FetchDescriptor<Override>())) ?? []
        for (key, example) in PersonalClassifier.examples(from: receipts, overrides: overrides) {
            context.insert(TrainingExample(text: example.text, itemKey: key, storeKind: example.storeKind,
                                           storeKey: example.storeKey, categoryID: example.category,
                                           corrected: example.corrected))
        }
        for receipt in receipts {
            if let filename = receipt.imageFilename { try? imageStore.delete(filename: filename) }
            context.delete(receipt)   // its line items cascade
        }
        try? context.save()
        return receipts.count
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