import Foundation

/// Full product names the app knows (`product_catalog.csv`, built from the
/// training seed by `Training/build_catalog.py`). A decoded receipt line is
/// matched against them to show a proper name ("Jnj Dwbry Blbry Chs Ck" →
/// "Jack n Jill Dewberry Blueberry Cheesecake").
struct ProductCatalog {
    struct Product {
        let name: String
        let category: CategoryID?
        fileprivate let words: [String]
        fileprivate let initials: Set<Character>
    }

    struct Match {
        let name: String
        let category: CategoryID?
        let alignment: NameMatcher.Alignment
        var score: Double { alignment.score }
    }

    let products: [Product]

    init(_ entries: [(name: String, category: CategoryID?)]) {
        products = entries.compactMap { entry in
            let words = NameMatcher.tokens(entry.name)
            guard !words.isEmpty else { return nil }
            return Product(name: entry.name, category: entry.category, words: words,
                           initials: Set(words.compactMap(\.first)))
        }
    }

    /// The bundled catalog, loaded once.
    static let bundled: ProductCatalog = {
        let bundle = Bundle(for: BundleToken.self)
        guard let url = bundle.url(forResource: "product_catalog", withExtension: "csv"),
              let text = try? String(contentsOf: url, encoding: .utf8) else {
            assertionFailure("product_catalog.csv missing from bundle")
            return ProductCatalog([])
        }
        return ProductCatalog(parse(text))
    }()

    private final class BundleToken {}

    static func parse(_ text: String) -> [(name: String, category: CategoryID?)] {
        text.split(whereSeparator: \.isNewline).dropFirst().compactMap { line in
            guard let comma = line.lastIndex(of: ",") else { return nil }
            let name = line[..<comma].trimmingCharacters(in: .whitespaces)
            let category = CategoryID(rawValue: line[line.index(after: comma)...].trimmingCharacters(in: .whitespaces))
            return name.isEmpty ? nil : (name, category)
        }
    }

    /// The best matches for a decoded line, highest first, one per name.
    /// `store` is the store's name, whose words a product may carry for free.
    func matches(for text: String, store: String? = nil, limit: Int = 4, minimum: Double = 0.5) -> [Match] {
        let tokens = NameMatcher.tokens(text)
        let free = Set(store.map(NameMatcher.words) ?? [])
        guard !tokens.isEmpty else { return [] }
        let firsts = Set(tokens.compactMap(\.first))
        var found: [Match] = []
        for product in products where !product.initials.isDisjoint(with: firsts) {
            let alignment = NameMatcher.align(tokens: tokens, words: product.words, free: free)
            if alignment.score >= minimum {
                found.append(Match(name: product.name, category: product.category, alignment: alignment))
            }
        }
        // Ties go to the shorter name: the receipt printed fewer extra words.
        found.sort { $0.score != $1.score ? $0.score > $1.score : $0.name.count < $1.name.count }
        return Array(found.prefix(limit))
    }
}
