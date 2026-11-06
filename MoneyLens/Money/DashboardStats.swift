import Foundation

struct CurrencyTotal: Identifiable {
    let currency: String
    let total: Decimal
    var id: String { currency }
}

struct CategoryTotal: Identifiable {
    let category: Category?
    let currency: String
    let total: Decimal
    let count: Int

    var id: String { (category?.id ?? "uncategorized") + "|" + currency }
    var categoryName: String { category?.name ?? "Uncategorized" }
}

enum DashboardStats {
    /// Totals are grouped per currency: receipts of different currencies are
    /// never blended into one number.
    static func totalsByCurrency(_ receipts: [Receipt]) -> [CurrencyTotal] {
        var totals: [String: Decimal] = [:]
        for receipt in receipts {
            totals[receipt.currencyCode, default: 0] += MoneyRules.dashboardTotal(receipt)
        }
        return totals
            .map { CurrencyTotal(currency: $0.key, total: $0.value) }
            .sorted { $0.currency < $1.currency }
    }

    /// Category totals come from line-item categories when the receipt is
    /// itemized, and from the receipt-level category when it is not.
    static func categoryTotals(_ receipts: [Receipt]) -> [CategoryTotal] {
        var buckets: [String: CategoryTotal] = [:]
        func add(_ category: Category?, _ currency: String, _ amount: Decimal, _ count: Int) {
            let key = (category?.id ?? "uncategorized") + "|" + currency
            if let existing = buckets[key] {
                buckets[key] = CategoryTotal(
                    category: category,
                    currency: currency,
                    total: existing.total + amount,
                    count: existing.count + count
                )
            } else {
                buckets[key] = CategoryTotal(category: category, currency: currency, total: amount, count: count)
            }
        }
        for receipt in receipts {
            if receipt.lineItems.isEmpty {
                add(receipt.receiptCategory, receipt.currencyCode, MoneyRules.dashboardTotal(receipt), 1)
            } else {
                for item in receipt.lineItems {
                    add(item.category, receipt.currencyCode, item.lineTotal, 1)
                }
            }
        }
        return buckets.values
            .filter { !($0.category == nil && $0.total == 0) }
            .sorted { $0.total > $1.total }
    }

    /// The category most of a receipt's money went to: the receipt-level
    /// category when it has no items, else the item category with the
    /// largest line total.
    static func mainCategory(of receipt: Receipt) -> Category? {
        guard !receipt.lineItems.isEmpty else { return receipt.receiptCategory }
        var sums: [String: (Category, Decimal)] = [:]
        for item in receipt.lineItems {
            guard let category = item.category else { continue }
            sums[category.id, default: (category, 0)].1 += item.lineTotal
        }
        return sums.values.max { $0.1 < $1.1 }?.0
    }
}
