import XCTest
@testable import MoneyLens

/// How well receipt short forms are turned into the names people would write
/// (`Training/name_eval.csv`). Each line runs through the parser and the
/// classifier's name chooser, as a scanned line does.
///
/// - word recall: share of expected words the final name contains;
/// - word precision: share of the final name's words that were expected
///   (catalog names that add a correct word, e.g. "Shampoo", cost a little);
/// - fully decoded: lines whose name contains every expected word.
final class NameEvalTests: XCTestCase {
    struct Row { let printed, expected, store, set: String }

    static func rows() throws -> [Row] {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "name_eval", withExtension: "csv"))
        return try String(contentsOf: url, encoding: .utf8)
            .split(whereSeparator: \.isNewline)
            .filter { !$0.hasPrefix("#") }
            .dropFirst()
            .map { line in
                let f = line.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
                return Row(printed: f[0], expected: f[1], store: f[2], set: f[3])
            }
    }

    /// Lowercase alphanumeric words, numbers dropped.
    static func words(_ s: String) -> [String] {
        s.lowercased()
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map(String.init)
            .filter { $0.contains(where: \.isLetter) }
    }

    struct Score {
        var expected = 0, recalled = 0, produced = 0, precise = 0, lines = 0, full = 0
        var misses: [String] = []
        var recall: Double { Double(recalled) / Double(max(expected, 1)) }
        var precision: Double { Double(precise) / Double(max(produced, 1)) }
    }

    /// Both directions of word joining count as a match: "Sky Flakes" vs
    /// "Skyflakes".
    static func compare(expected: [String], got: [String]) -> (recalled: Int, precise: Int) {
        let gotSet = Set(got)
        let gotPairs = Set(zip(got, got.dropFirst()).map { $0 + $1 })
        let expPairs = Set(zip(expected, expected.dropFirst()).map { $0 + $1 })
        var recalled = 0
        for (i, word) in expected.enumerated() {
            let joinedNext = i + 1 < expected.count ? word + expected[i + 1] : nil
            let joinedPrev = i > 0 ? expected[i - 1] + word : nil
            if gotSet.contains(word) || gotPairs.contains(word)
                || joinedNext.map(gotSet.contains) == true || joinedPrev.map(gotSet.contains) == true {
                recalled += 1
            }
        }
        let expSet = Set(expected)
        let precise = got.enumerated().filter { i, word in
            expSet.contains(word) || expPairs.contains(word)
                || (i + 1 < got.count && expSet.contains(word + got[i + 1]))
                || (i > 0 && expSet.contains(got[i - 1] + word))
        }.count
        return (recalled, precise)
    }

    static func evaluate(set: String? = nil) throws -> Score {
        let classifier = try XCTUnwrap(CoreMLItemClassifier.loadFromBundle())
        let categories = CategoryID.allCases.map { MoneyLens.Category(id: $0.rawValue, name: $0.displayName, isBuiltIn: true) }
        var score = Score()
        for row in try rows() where set == nil || row.set == set {
            let parsed = try RegexReceiptParser(currencyCode: "PHP")
                .parse(lines: [row.store.isEmpty ? "STORE" : row.store, "\(row.printed) 10.00", "TOTAL 10.00"])
            let line = parsed.lines.first
            var name = "(not parsed)"
            if let line {
                let service = ClassifierService(classifier: classifier, overrides: [], categories: categories,
                                                store: parsed.store, merchant: parsed.merchant, names: NameChooser())
                name = service.resolve(line.name, printed: line.printedText).displayName ?? line.name
            }
            let expected = words(row.expected), got = words(name)
            let (recalled, precise) = compare(expected: expected, got: got)
            score.lines += 1
            score.expected += expected.count
            score.recalled += recalled
            score.produced += got.count
            score.precise += precise
            if recalled == expected.count { score.full += 1 } else {
                score.misses.append("\(row.printed) → \(name) (want \(row.expected))")
            }
        }
        return score
    }

    func testNameReport() throws {
        for set in ["curation", "holdout"] {
            let s = try Self.evaluate(set: set)
            print(String(format: "NAMES %@: fully decoded %d/%d (%.1f%%), word recall %.1f%%, word precision %.1f%%",
                         set, s.full, s.lines, Double(s.full) / Double(max(s.lines, 1)) * 100,
                         s.recall * 100, s.precision * 100))
            print(s.misses.map { "NAMES-MISS|\(set)| " + $0 }.joined(separator: "\n"))
        }
    }
}
