import XCTest
@testable import MoneyLens

/// The honest score: lines from receipt photos in Fixtures/HoldoutReceipts,
/// which were never used to train the model or to pick seed products.
/// Each line runs through the whole app pipeline: the store is read from the
/// header, the line is decoded, named and categorized.
final class HoldoutEvalTests: XCTestCase {
    /// `extra`: another line printed on that receipt ("Dine In"), when it tells
    /// the app something about the store.
    struct Row { let text, category, store, source, extra: String }

    static func rows() throws -> [Row] {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "holdout_eval", withExtension: "csv"))
        return try String(contentsOf: url, encoding: .utf8)
            .split(whereSeparator: \.isNewline).dropFirst()
            .map { line in
                let f = line.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
                return Row(text: f[0], category: f[1], store: f[2], source: f[3], extra: f.count > 4 ? f[4] : "")
            }
    }

    struct Score {
        var correct = 0, total = 0, renamed = 0, guesses = 0
        var misses: [String] = []
        var accuracy: Double { Double(correct) / Double(max(total, 1)) }
    }

    static func evaluate(names: NameChooser, verbose: Bool = false) throws -> Score {
        let classifier = try XCTUnwrap(CoreMLItemClassifier.loadFromBundle())
        let categories = CategoryID.allCases.map { MoneyLens.Category(id: $0.rawValue, name: $0.displayName, isBuiltIn: true) }
        var score = Score()
        var log: [String] = []
        for row in try rows() {
            let header = row.store.isEmpty ? "STORE" : row.store
            var lines = [header, "\(row.text) 10.00", "TOTAL 10.00"]
            if !row.extra.isEmpty {
                // Priced extras (service charge) print after the items; others before.
                lines.insert(row.extra, at: row.extra.contains(".") ? 2 : 1)
            }
            let parsed = try RegexReceiptParser(currencyCode: "PHP").parse(lines: lines)
            guard let line = parsed.lines.first else {
                score.total += 1; score.misses.append("\(row.text): not parsed"); continue
            }
            let service = ClassifierService(classifier: classifier, overrides: [], categories: categories,
                                            store: parsed.store, merchant: parsed.merchant, names: names)
            let resolved = service.resolve(line.name, printed: line.printedText)
            let got = resolved.category?.id ?? "nil"
            score.total += 1
            if got == row.category { score.correct += 1 } else {
                score.misses.append("\(row.text) → \(resolved.displayName ?? line.name): want \(row.category), got \(got) [\(resolved.source)]")
            }
            if resolved.displayName != nil { score.renamed += 1 }
            if resolved.nameIsGuess { score.guesses += 1 }
            if verbose {
                log.append("HOLD| \(row.text) | \(line.name) | \(resolved.displayName ?? "") | \(resolved.nameIsGuess ? "guess" : "") | \(got) | \(row.category)")
            }
        }
        if verbose { print(log.joined(separator: "\n")) }
        return score
    }

    func testHoldoutReport() throws {
        let without = try Self.evaluate(names: NameChooser(catalog: ProductCatalog([])))
        let with = try Self.evaluate(names: NameChooser(), verbose: true)
        print(String(format: "HOLDOUT categories: without catalog %d/%d (%.1f%%), with catalog %d/%d (%.1f%%); renamed %d, best guesses %d",
                     without.correct, without.total, without.accuracy * 100,
                     with.correct, with.total, with.accuracy * 100, with.renamed, with.guesses))
        print("HOLDOUT misses:\n" + with.misses.joined(separator: "\n"))
        XCTAssertGreaterThanOrEqual(with.accuracy, Self.floor)
    }

    /// Raise as the pipeline improves; never tune the pipeline on these lines.
    static let floor = 0.8
}
