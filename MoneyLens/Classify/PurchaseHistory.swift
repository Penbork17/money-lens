import Foundation

/// Items already saved from earlier receipts. When the same store prints a
/// line that reads like one you bought before, at a similar price, it is almost
/// certainly the same product: reuse the name and category it ended up with.
/// Catches what an exact learned rename can't, like OCR reading "MAGCS DRMSTCK"
/// one week and "MAG CS DRMSTCK" the next.
struct PurchaseHistory {
    struct Purchase {
        let storeKey: String
        let printed: String
        let name: String
        let category: Category?
        /// The category was settled (not left in the "Needs a look" inbox).
        let categoryIsSettled: Bool
        let unitPrice: Decimal
        fileprivate let tokens: [String]

        init(storeKey: String, printed: String, name: String, category: Category?,
             categoryIsSettled: Bool, unitPrice: Decimal) {
            self.storeKey = storeKey
            self.printed = printed
            self.name = name
            self.category = category
            self.categoryIsSettled = categoryIsSettled
            self.unitPrice = unitPrice
            self.tokens = NameMatcher.tokens(printed)
        }
    }

    struct Match {
        let purchase: Purchase
        let score: Double
    }

    let purchases: [Purchase]

    init(_ purchases: [Purchase]) { self.purchases = purchases }

    static let empty = PurchaseHistory([])

    /// Builds the history from saved receipts, newest first.
    init(receipts: [Receipt]) {
        purchases = receipts.sorted { $0.date > $1.date }.flatMap { receipt in
            let key = ItemKey.normalize(receipt.merchant)
            return receipt.lineItems.compactMap { item -> Purchase? in
                guard !key.isEmpty, let printed = item.printedName, !printed.isEmpty,
                      !item.name.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
                return Purchase(storeKey: key, printed: printed, name: item.name, category: item.category,
                                categoryIsSettled: !item.needsReview, unitPrice: item.unitPrice)
            }
        }
    }

    /// Same store, near-identical printed text: a strong match on its own. A
    /// looser text match counts when the price is also close.
    static let strong = 0.9
    static let withPrice = 0.78

    func match(printed: String, store: String?, unitPrice: Decimal?) -> Match? {
        guard let store else { return nil }
        let key = ItemKey.normalize(store)
        let tokens = NameMatcher.tokens(printed)
        guard !key.isEmpty, !tokens.isEmpty else { return nil }

        var best: Match?
        for purchase in purchases where purchase.storeKey == key {
            // Symmetric, so neither side's extra words win by default.
            let score = min(NameMatcher.score(tokens: tokens, words: purchase.tokens),
                            NameMatcher.score(tokens: purchase.tokens, words: tokens))
            let priceClose = unitPrice.map { Self.isClose($0, purchase.unitPrice) } ?? false
            guard score >= Self.strong || (score >= Self.withPrice && priceClose) else { continue }
            if score > (best?.score ?? 0) { best = Match(purchase: purchase, score: score) }
        }
        return best
    }

    /// Within 15%: prices drift, but not by much between visits.
    static func isClose(_ a: Decimal, _ b: Decimal) -> Bool {
        guard a > 0, b > 0 else { return false }
        let ratio = NSDecimalNumber(decimal: a / b).doubleValue
        return ratio >= 0.85 && ratio <= 1.0 / 0.85
    }
}
