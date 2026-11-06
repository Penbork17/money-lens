import Foundation

/// Filtering for the Receipts tab: free text, a category, and a period.
struct ReceiptSearch {
    var text: String = ""
    /// Category id, or nil for every category.
    var categoryID: String?
    var period: SpendingPeriod = .all

    /// Receipts matching every filter, newest first.
    func results(in receipts: [Receipt], now: Date = .now, calendar: Calendar = .current) -> [Receipt] {
        let interval = period.interval(containing: now, calendar: calendar)
        let query = Self.fold(text)
        return period.receipts(receipts, in: interval)
            .filter { categoryID == nil || amount(of: $0) > 0 }
            .filter { query.isEmpty || matches($0, query) }
            .sorted { $0.date > $1.date }
    }

    /// What a receipt counts toward the current filter: only its items in
    /// the chosen category, else its whole total.
    func amount(of receipt: Receipt) -> Decimal {
        guard let categoryID else { return MoneyRules.dashboardTotal(receipt) }
        if receipt.lineItems.isEmpty {
            return receipt.receiptCategory?.id == categoryID ? MoneyRules.dashboardTotal(receipt) : 0
        }
        return receipt.lineItems
            .filter { $0.category?.id == categoryID }
            .reduce(0) { $0 + $1.lineTotal }
    }

    /// Totals per currency for a result set.
    func totals(of receipts: [Receipt]) -> [CurrencyTotal] {
        var sums: [String: Decimal] = [:]
        for receipt in receipts { sums[receipt.currencyCode, default: 0] += amount(of: receipt) }
        return sums.map { CurrencyTotal(currency: $0.key, total: $0.value) }.sorted { $0.currency < $1.currency }
    }

    /// Store name, any item name, or what was printed; ignoring case and
    /// accents so "pina" finds "Piña".
    private func matches(_ receipt: Receipt, _ query: String) -> Bool {
        if Self.fold(receipt.merchant).contains(query) { return true }
        return receipt.lineItems.contains { item in
            Self.fold(item.name).contains(query) || Self.fold(item.printedName ?? "").contains(query)
        }
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
