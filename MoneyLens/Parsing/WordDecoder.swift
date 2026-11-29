import Foundation
import UIKit

/// Decodes printed words the abbreviation table doesn't know, the way a
/// person reads a receipt: against every word in the product catalog.
///
/// POS terminals shorten names in two ways, and a printed word is matched
/// against catalog words that could have produced it:
/// - **cut off** at the column limit, so only the last word of a line:
///   "HOTCAK" → hotcake, "COMPLET" → complete, "PURPL" → purple;
/// - **vowels dropped**, anywhere: "PRCENT" → percent, "SFGD" → safeguard,
///   "BLCHF" → bleach (letters in order, same first letter).
///
/// Candidates are weighed by how often the word appears in the catalog and
/// whether it belongs to what this kind of store sells. A word is only
/// replaced when one candidate clearly wins; otherwise it stays as printed,
/// because a wrong expansion is worse than none.
///
/// Pharmacy shorthand ("TAB", "CAP", "SUS", "SYR DISP") is expanded only on
/// medicine lines, where it is unambiguous.
enum WordDecoder {
    struct Entry {
        let word: String
        let count: Int
        let categories: Set<CategoryID>
    }

    /// Catalog and abbreviation-table words, by first letter.
    static let vocabulary: [Character: [Entry]] = build(
        catalog: ProductCatalog.bundled.products.map { ($0.name, $0.category) },
        extra: ReceiptAbbreviations.pairs.map(\.1))

    static func build(catalog: [(String, CategoryID?)], extra: [String]) -> [Character: [Entry]] {
        var counts: [String: Int] = [:]
        var categories: [String: Set<CategoryID>] = [:]
        func add(_ text: String, _ category: CategoryID?) {
            for word in words(text) where word.count >= 3 {
                counts[word, default: 0] += 1
                if let category { categories[word, default: []].insert(category) }
            }
        }
        catalog.forEach { add($0.0, $0.1) }
        extra.forEach { add($0, nil) }
        medicalWords.forEach { add($0, .health) }
        return Dictionary(grouping: counts.map { Entry(word: $0.key, count: $0.value, categories: categories[$0.key] ?? []) },
                          by: { $0.word.first! })
    }

    static let known: Set<String> = Set(vocabulary.values.joined().map(\.word))

    /// Decodes `name`. `categories` are what the store mostly sells (empty
    /// when unknown); `medical` says the line is a medicine.
    /// `printedLength`: characters in the line as printed. Only a line long
    /// enough to have reached the receipt's column limit can be cut off.
    static func decode(_ name: String, categories: Set<CategoryID>, medical: Bool, printedLength: Int = 0) -> String {
        var tokens = name.split(separator: " ").map(String.init)
        guard !tokens.isEmpty else { return name }
        let categories = medical ? categories.union([.health, .essentials]) : categories
        let lastWord = printedLength >= minimumCutOffLength ? tokens.lastIndex { $0.contains(where: \.isLetter) } : nil
        let lowered = tokens.map { $0.lowercased() }

        for index in tokens.indices {
            let core = lowered[index].filter(\.isLetter)
            guard core.count == lowered[index].count else { continue }   // leave "C/wine", "2-wk"
            if medical, let full = pharmacy(core, line: lowered) {
                tokens[index] = full
                continue
            }
            guard core.count >= 3, !known.contains(core), !ReceiptAbbreviations.shortForms.contains(core),
                  !isSizeFragment(core), !isEnglishWord(core) else { continue }
            if let split = splitKnownPrefix(core) {
                tokens[index] = split.map(capitalized).joined(separator: " ")
                continue
            }
            if let word = best(for: core, truncatable: index == lastWord, categories: categories) {
                tokens[index] = capitalized(word)
            }
        }
        return tokens.joined(separator: " ")
    }

    /// POS terminals print 16–40 characters per name; shorter lines were
    /// printed in full.
    static let minimumCutOffLength = 16

    /// The clear winner among catalog words this printed word could be short
    /// for, or nil.
    static func best(for token: String, truncatable: Bool, categories: Set<CategoryID>) -> String? {
        guard let first = token.first, let entries = vocabulary[first] else { return nil }
        let sparse = vowelShare(token) <= 0.25
        var scored: [(word: String, score: Double)] = []
        let innerVowels = token.dropFirst().contains { "aeiou".contains($0) }
        for entry in entries where entry.word.count > token.count {
            let w = entry.word
            // A word from another kind of shop is not what this store printed
            // ("SNB" at a supermarket is not Sinutab).
            if !categories.isEmpty, categories.isDisjoint(with: entry.categories) { continue }
            var score: Double
            if truncatable, token.count >= 4, w.hasPrefix(token), w.count - token.count <= 4 {
                score = 1.0
            } else if sparse, token.count >= 4, isSubsequence(token, of: w),
                      w.last == token.last || w.count - token.count <= 2,
                      w.count <= token.count * 2 + 1, droppedConsonants(token, from: w) <= 1,
                      // A printed vowel means the clerk kept vowels: one
                      // missing letter is more likely a typo than a short form.
                      !innerVowels || w.count - token.count >= 2 {
                score = Double(token.count) / Double(w.count)
            } else {
                continue
            }
            score += log(Double(entry.count) + 1) * 0.5
            if !categories.isDisjoint(with: entry.categories) { score += 1.5 }
            scored.append((w, score))
        }
        // "hotcake" and "hotcakes" are one answer: keep the singular.
        let words = Set(scored.map(\.word))
        scored = scored.filter { !($0.word.hasSuffix("s") && words.contains(String($0.word.dropLast()))) }
        scored.sort { $0.score > $1.score }
        guard let top = scored.first else { return nil }
        if scored.count > 1, top.score - scored[1].score < 0.7 { return nil }
        return top.word
    }

    /// "plusfct" → ["plus", "fct"]: a glued known word with a short tail.
    static func splitKnownPrefix(_ token: String) -> [String]? {
        guard token.count >= 7 else { return nil }
        for length in stride(from: token.count - 2, through: 4, by: -1) {
            let head = String(token.prefix(length))
            let tail = String(token.dropFirst(length))
            // The tail must look like a code ("fct"), not a word part ("zar").
            if known.contains(head), tail.count <= 4, !tail.contains(where: { "aeiou".contains($0) }) {
                return [head, tail]
            }
        }
        return nil
    }

    /// Pharmacy shorthand, used only on medicine lines.
    static func pharmacy(_ token: String, line: [String]) -> String? {
        switch token {
        case "tab", "tabs": return "Tablet"
        case "ctab": return "Chewable Tablet"
        case "cap", "caps": return "Capsule"
        case "sus", "susp": return "Suspension"
        case "neb", "nebs": return "Nebule"
        case "inj": return "Injection"
        case "syr", "syrup":
            // A syringe is sold by volume in cc, "disposable" or "oral".
            let syringe = line.contains { ["disp", "disposable", "cc", "oral", "insulin", "ter", "terumo"].contains($0) }
            return syringe ? "Syringe" : (token == "syr" ? "Syrup" : nil)
        case "disp": return "Disposable"
        default: return nil
        }
    }

    private static let medicalWords = [
        "tablet", "capsule", "suspension", "syrup", "syringe", "nebule", "injection",
        "ointment", "drops", "solution", "chewable", "disposable", "insulin",
    ]

    /// Letters of `long` that `short` left out, other than vowels. Shortening
    /// by dropping vowels leaves the consonants: "prcent" is percent, not
    /// parchment (which would also drop h and m).
    static func droppedConsonants(_ short: String, from long: String) -> Int {
        var remaining = Array(short)
        var dropped = 0
        for c in long {
            if let first = remaining.first, first == c { remaining.removeFirst() }
            else if !"aeiouy".contains(c) { dropped += 1 }
        }
        return dropped
    }

    /// "mlx" in "270mlx3", "gx", "pcs": a size or pack count, not a word.
    static func isSizeFragment(_ token: String) -> Bool {
        token.range(of: #"^(?:ml|g|kg|l|ltr|oz|pcs?|pk|s|ct)x?$"#, options: .regularExpression) != nil
    }

    /// A correctly spelled English word ("stuff", "blend") is printed in
    /// full, so it is never expanded into a longer one.
    static func isEnglishWord(_ token: String) -> Bool {
        lock.lock(); defer { lock.unlock() }
        if let cached = englishCache[token] { return cached }
        let range = checker.rangeOfMisspelledWord(in: token, range: NSRange(location: 0, length: (token as NSString).length),
                                                  startingAt: 0, wrap: false, language: "en_US")
        let isWord = range.location == NSNotFound
        englishCache[token] = isWord
        return isWord
    }

    private static let checker = UITextChecker()
    private static let lock = NSLock()
    nonisolated(unsafe) private static var englishCache: [String: Bool] = [:]

    static func words(_ text: String) -> [String] {
        text.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init)
    }

    static func vowelShare(_ token: String) -> Double {
        Double(token.filter { "aeiou".contains($0) }.count) / Double(max(token.count, 1))
    }

    static func isSubsequence(_ short: String, of long: String) -> Bool {
        var iterator = long.makeIterator()
        return short.allSatisfy { c in
            while let next = iterator.next() { if next == c { return true } }
            return false
        }
    }

    private static func capitalized(_ word: String) -> String {
        word.prefix(1).uppercased() + word.dropFirst()
    }
}
