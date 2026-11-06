import Foundation

/// Scores how well a decoded receipt line matches a full product name, the
/// way people read receipts: each printed word should be a known word, the
/// start of one ("Hlds" → Holds), or its letters in order with the first
/// letter kept ("Dwbry" → Dewberry, "Tpste" → Toothpaste). Words are aligned
/// in order, so "Chs Ck" can cover "Cheesecake" and "Mysan" can cover "M.Y. San".
///
/// The score is 0…1: the share of the printed letters explained, minus a
/// small cost for each catalog word the receipt left out.
enum NameMatcher {
    /// Above this the name is shown as fact.
    static let confident = 0.85
    /// Above this the name is shown as a marked best guess.
    static let plausible = 0.65

    /// Cost of a catalog word the receipt didn't print ("Gardenia *Classic* White Bread").
    private static let skippedWordCost = 0.08

    /// Printed words worth matching: letters kept, sizes and counts dropped.
    static func tokens(_ text: String) -> [String] {
        words(text).filter { word in
            word.contains(where: \.isLetter) && word.range(of: sizePattern, options: .regularExpression) == nil
        }
    }

    /// Lowercased words with punctuation folded ("Dr. Wong's" → dr, wongs).
    static func words(_ text: String) -> [String] {
        let folded = text.lowercased()
            .folding(options: .diacriticInsensitive, locale: nil)
            .replacingOccurrences(of: "'", with: "")
            .replacingOccurrences(of: "’", with: "")
            .replacingOccurrences(of: ".", with: "")
        return folded.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
    }

    /// "135g", "5s", "x3", and unit words left behind on their own ("Mlx", "S").
    private static let sizePattern = #"^(?:\d*(?:\.\d+)?(?:g|kg|mg|ml|mlx|l|ltr|oz|pcs?|s|x|ply|cc)|\d+(?:\.\d+)?|x\d+)$"#

    /// How a printed line lines up with one product name.
    struct Alignment {
        var score: Double = 0
        /// Printed words (2+ letters) the product name doesn't explain.
        var unexplained = 0
        /// Printed words that matched only as a short form ("Dwbry").
        var abbreviated = 0
        /// Product words the receipt didn't print (store-name words excluded).
        var added = 0
    }

    /// Alignment score of printed `tokens` against product `words`.
    static func score(tokens: [String], words: [String], free: Set<String> = []) -> Double {
        align(tokens: tokens, words: words, free: free).score
    }

    /// Aligns printed `tokens` with product `words` in order. Product words in
    /// `free` (the store's own name: "Jollibee" in "Jollibee Chickenjoy" on a
    /// Jollibee receipt) cost nothing to leave out.
    static func align(tokens: [String], words: [String], free: Set<String> = []) -> Alignment {
        let n = tokens.count, m = words.count
        guard n > 0, m > 0 else { return Alignment(unexplained: n) }
        let weights = tokens.map { Double($0.count) }
        let total = weights.reduce(0, +)

        // best[i][j]: best alignment of the first i tokens with the first j words.
        var best = Array(repeating: Array(repeating: Alignment?.none, count: m + 1), count: n + 1)
        best[0][0] = Alignment()
        for i in 0...n {
            for j in 0...m {
                guard let here = best[i][j] else { continue }
                func relax(_ a: Int, _ b: Int, _ gain: Double, explained: Bool = true,
                           abbreviated: Bool = false, added: Bool = false) {
                    var next = here
                    next.score += gain
                    if !explained { next.unexplained += 1 }
                    if abbreviated { next.abbreviated += 1 }
                    if added { next.added += 1 }
                    if best[a][b].map({ next.score > $0.score }) ?? true { best[a][b] = next }
                }
                if i < n { relax(i + 1, j, 0, explained: tokens[i].count < 2) }   // printed word unexplained
                if j < m {                                                          // product word not printed
                    let isFree = free.contains(words[j])
                    relax(i, j + 1, isFree ? 0 : -skippedWordCost, added: !isFree)
                }
                guard i < n, j < m else { continue }
                let one = wordScore(tokens[i], words[j])
                if one > 0 { relax(i + 1, j + 1, weights[i] / total * one, abbreviated: one < 1) }
                if j + 1 < m {                                                      // "mysan" ~ "my" + "san"
                    let raw = wordScore(tokens[i], words[j] + words[j + 1])
                    if raw > 0 { relax(i + 1, j + 2, weights[i] / total * raw * 0.95, abbreviated: raw < 1) }
                }
                if i + 1 < n {                                                      // "chs" + "ck" ~ "cheesecake"
                    let glued = wordScore(tokens[i] + tokens[i + 1], words[j]) * 0.95
                    if glued > 0 {
                        relax(i + 2, j + 1, (weights[i] + weights[i + 1]) / total * glued, abbreviated: true)
                    }
                }
            }
        }
        var result = best[n][m] ?? Alignment(unexplained: n)
        result.score = max(0, result.score)
        return result
    }

    /// How well one printed word stands for one product word.
    static func wordScore(_ printed: String, _ word: String) -> Double {
        if printed == word { return 1 }
        let p = Array(printed), w = Array(word)
        guard let first = p.first, first == w.first else {
            return p.count >= 5 && w.count >= 5 && editDistanceIsOne(p, w) ? 0.85 : 0
        }
        let ratio = Double(p.count) / Double(w.count)
        if p.count == 1 { return 0.5 }
        if p.count < w.count, word.hasPrefix(printed) { return 0.75 + 0.25 * ratio }
        if p.count < w.count, isSubsequence(p, of: w) { return 0.55 + 0.35 * ratio }
        if p.count >= 5, w.count >= 5, editDistanceIsOne(p, w) { return 0.85 }   // OCR slip
        return 0
    }

    private static func isSubsequence(_ small: [Character], of large: [Character]) -> Bool {
        var index = 0
        for c in large where index < small.count && c == small[index] { index += 1 }
        return index == small.count
    }

    private static func editDistanceIsOne(_ a: [Character], _ b: [Character]) -> Bool {
        guard abs(a.count - b.count) <= 1, a != b else { return false }
        var i = 0, j = 0, edits = 0
        while i < a.count && j < b.count {
            if a[i] == b[j] { i += 1; j += 1; continue }
            edits += 1
            if edits > 1 { return false }
            if a.count > b.count { i += 1 } else if a.count < b.count { j += 1 } else { i += 1; j += 1 }
        }
        return edits + (a.count - i) + (b.count - j) <= 1
    }
}
