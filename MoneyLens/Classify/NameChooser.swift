import Foundation

/// Picks the name to show for a scanned line, in this order:
/// 1. a rename you taught for this printed text (handled by ClassifierService);
/// 2. what the line ended up as the last time this store printed it
///    (`PurchaseHistory`);
/// 3. the best full product name in the catalog (`ProductCatalog`);
/// 4. the decoded text as is.
///
/// A catalog name replaces the decoded text only when it explains every
/// printed word. It may add words the receipt left out ("Teriyaki" →
/// "Teriyaki Chicken") only when the receipt was visibly shortened; a line
/// printed in plain words keeps its words.
struct NameChooser {
    enum Source: String {
        case printed, learned, history, catalog
    }

    struct Choice {
        let name: String
        let source: Source
        /// Not certain: shown as a "best guess" and sent to the inbox.
        let isGuess: Bool
        /// A category that comes with the name (history, or a confident catalog match).
        let category: Category?
        let catalogCategory: CategoryID?
        /// Other names worth offering, best first (includes the decoded text when renamed).
        let suggestions: [String]
    }

    let catalog: ProductCatalog
    let history: PurchaseHistory

    init(catalog: ProductCatalog = .bundled, history: PurchaseHistory = .empty) {
        self.catalog = catalog
        self.history = history
    }

    /// When the top two names are this close the pick is only a guess.
    static let margin = 0.04

    /// - Parameters:
    ///   - decoded: the line after abbreviation decoding.
    ///   - printed: the line as printed on the receipt (defaults to `decoded`).
    ///   - store: the receipt's store name.
    func choose(decoded: String, printed: String? = nil, store: String? = nil, unitPrice: Decimal? = nil) -> Choice {
        if let past = history.match(printed: decoded, store: store, unitPrice: unitPrice) {
            let name = past.purchase.name
            return Choice(name: name, source: .history, isGuess: false,
                          category: past.purchase.categoryIsSettled ? past.purchase.category : nil,
                          catalogCategory: nil,
                          suggestions: Self.distinct([decoded], excluding: name))
        }

        let matches = catalog.matches(for: decoded, store: store)
        // Keeping the printed words can still borrow the category when every
        // close product agrees: "Chickenjoy" is dining whichever one it is.
        let close = matches.filter { $0.alignment.unexplained == 0 && $0.score >= NameMatcher.confident - 0.1 }
        let sharedCategory = Set(close.map(\.category)).count == 1 ? close.first?.category : nil
        let keep = Choice(name: decoded, source: .printed, isGuess: false, category: nil, catalogCategory: sharedCategory,
                          suggestions: Self.distinct(matches.filter { $0.score >= 0.6 }.map(\.name), excluding: decoded))
        guard let top = matches.first, top.alignment.unexplained == 0 else { return keep }

        let shortened = top.alignment.abbreviated > 0 || Self.wasShortened(printed: printed ?? decoded, decoded: decoded)
        let isGuess: Bool
        if !shortened {
            // Plain words: only take a better spelling of the same words.
            guard top.alignment.added == 0 else { return keep }
            isGuess = false
        } else {
            guard top.score >= NameMatcher.plausible else { return keep }
            let rival = matches.dropFirst().first { $0.name.caseInsensitiveCompare(top.name) != .orderedSame }
            let close = rival.map { $0.score >= top.score - Self.margin } ?? false
            isGuess = top.score < NameMatcher.confident || (close && top.score < 0.97)
        }
        let others = matches.dropFirst().filter { $0.score >= 0.6 }.map(\.name)
        // A guess between products of one category still settles the
        // category ("Jollibee Chickenjoy" or "... 2pc": dining either way).
        let contenders = matches.filter { $0.score >= top.score - Self.margin }
        let agreed = Set(contenders.map(\.category)).count == 1
        return Choice(name: top.name, source: .catalog, isGuess: isGuess, category: nil,
                      catalogCategory: isGuess && !agreed ? nil : top.category,
                      suggestions: Self.distinct(others + [decoded], excluding: top.name))
    }

    /// The decoder had to expand or split something: the printed words
    /// aren't the decoded words.
    static func wasShortened(printed: String, decoded: String) -> Bool {
        let split = RegexReceiptParser.splitConcatenated(printed)
        let before = NameMatcher.tokens(split).filter { $0.count >= 2 }
        let after = NameMatcher.tokens(decoded).filter { $0.count >= 2 }
        return before != after
    }

    private static func distinct(_ names: [String], excluding chosen: String, limit: Int = 3) -> [String] {
        var seen: Set<String> = [ItemKey.normalize(chosen)]
        var result: [String] = []
        for name in names where !name.trimmingCharacters(in: .whitespaces).isEmpty {
            if seen.insert(ItemKey.normalize(name)).inserted { result.append(name) }
            if result.count == limit { break }
        }
        return result
    }
}
