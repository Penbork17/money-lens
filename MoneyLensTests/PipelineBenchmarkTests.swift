import XCTest
import CoreImage
@testable import MoneyLens

/// End-to-end benchmark: every receipt photo in Fixtures goes through the
/// same `ReceiptScanner` the app uses (straighten → enhance → OCR → parse),
/// then each item is named and categorized.
///
/// Per photo it reports whether a total was read, whether the items add up
/// to it (a ground-truth-free check that the item list is complete and the
/// prices are right), and for photos with labelled lines in
/// `receipt_eval.csv` / `holdout_eval.csv`: how many labelled lines were
/// found, how faithfully OCR read them, and whether the category is right.
///
/// Lines print with a `BENCH` prefix:
///   xcodebuild test ... -only-testing:MoneyLensTests/PipelineBenchmarkTests | grep BENCH
final class PipelineBenchmarkTests: XCTestCase {
    struct Label { let text, category: String }

    /// Labelled lines by photo name ("images-50").
    static func labels() throws -> [String: [Label]] {
        var out: [String: [Label]] = [:]
        for (file, sourceColumn) in [("receipt_eval", 2), ("holdout_eval", 3)] {
            let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: file, withExtension: "csv"))
            for line in try String(contentsOf: url, encoding: .utf8).split(whereSeparator: \.isNewline).dropFirst() {
                let f = line.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
                out[f[sourceColumn], default: []].append(Label(text: f[0], category: f[1]))
            }
        }
        return out
    }

    static func photos() -> [URL] {
        let bundle = Bundle(for: Self.self)
        return ["jpeg", "jpg", "png"]
            .flatMap { bundle.urls(forResourcesWithExtension: $0, subdirectory: nil) ?? [] }
            .filter { $0.lastPathComponent.hasPrefix("images") }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    /// Lowercase letters and digits only.
    static func squash(_ s: String) -> String {
        String(s.lowercased().unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }.map(Character.init))
    }

    /// 1 − edit distance / longer length.
    static func similarity(_ a: String, _ b: String) -> Double {
        let a = Array(squash(a)), b = Array(squash(b))
        guard !a.isEmpty || !b.isEmpty else { return 1 }
        var row = Array(0...b.count)
        for i in 1...max(a.count, 1) where !a.isEmpty {
            var prev = row[0]; row[0] = i
            for j in stride(from: 1, through: b.count, by: 1) {
                let cur = row[j]
                row[j] = min(row[j] + 1, row[j - 1] + 1, prev + (a[i - 1] == b[j - 1] ? 0 : 1))
                prev = cur
            }
        }
        return 1 - Double(row[b.count]) / Double(max(a.count, b.count))
    }

    struct Totals {
        var photos = 0, withTotal = 0, balanced = 0, withItems = 0, knownStore = 0
        var labelled = 0, found = 0, exact = 0, fidelity = 0.0, correct = 0
        var seconds = 0.0
    }

    /// Photo number in its file name ("images-50" → 50; "images" → 1).
    static func number(_ url: URL) -> Int {
        Int(url.deletingPathExtension().lastPathComponent.split(separator: "-").last ?? "") ?? 1
    }

    /// Fixtures/Receipts: photos the seed data was curated from.
    func testBenchmarkCurationPhotos() async throws {
        try await run(set: "curation", Self.photos().filter { Self.number($0) < 50 })
    }

    /// Fixtures/HoldoutReceipts: photos kept out of curation.
    func testBenchmarkHoldoutPhotos() async throws {
        try await run(set: "holdout", Self.photos().filter { Self.number($0) >= 50 })
    }

    func run(set: String, _ photos: [URL]) async throws {
        let labels = try Self.labels()
        let classifier = try XCTUnwrap(CoreMLItemClassifier.loadFromBundle())
        let categories = CategoryID.allCases.map { MoneyLens.Category(id: $0.rawValue, name: $0.displayName, isBuiltIn: true) }
        var t = Totals()
        var misses: [String] = []

        for url in photos {
            let name = url.deletingPathExtension().lastPathComponent
            guard let input = CIImage(contentsOf: url) else { continue }
            let scanner = ReceiptScanner()
            let start = Date()
            let result = try await scanner.scan(input, isScanned: false, parser: RegexReceiptParser(currencyCode: "PHP"))
            t.seconds += Date().timeIntervalSince(start)
            t.photos += 1
            guard let result else { print("BENCH|\(name)|no result"); continue }
            let parsed = result.parsed
            if ProcessInfo.processInfo.environment["BENCH_OCR"] != nil {
                print(result.lines.map { "BENCH-OCR|\(name)| \($0)" }.joined(separator: "\n"))
                print(parsed.lines.map { "BENCH-ITEM|\(name)| \($0.printedText ?? "") => \($0.name) | \($0.quantity) x \($0.unitPrice)" }.joined(separator: "\n"))
            }
            let sum = parsed.lines.reduce(Decimal(0)) { $0 + $1.unitPrice * $1.quantity }
            let balanced = parsed.total.map { abs(NSDecimalNumber(decimal: $0 - sum).doubleValue) < 0.015 } ?? false
            if parsed.total != nil { t.withTotal += 1 }
            if balanced { t.balanced += 1 }
            if !parsed.lines.isEmpty { t.withItems += 1 }
            if parsed.store != nil { t.knownStore += 1 }

            let service = ClassifierService(classifier: classifier, overrides: [], categories: categories,
                                            store: parsed.store, merchant: parsed.merchant, names: NameChooser())
            var found = 0, correct = 0
            for label in labels[name] ?? [] {
                t.labelled += 1
                let best = parsed.lines
                    .map { ($0, Self.similarity($0.printedText ?? $0.name, label.text)) }
                    .max { $0.1 < $1.1 }
                guard let (line, score) = best, score >= 0.6 else {
                    misses.append("\(name)| NOT FOUND | \(label.text)")
                    continue
                }
                found += 1
                t.fidelity += score
                if score == 1 { t.exact += 1 }
                let got = service.resolve(line.name, printed: line.printedText, unitPrice: line.unitPrice)
                if got.category?.id == label.category { correct += 1 } else {
                    misses.append("\(name)| WRONG \(got.category?.id ?? "nil") want \(label.category) [\(got.source)] | \(label.text) → read \(line.printedText ?? line.name)")
                }
            }
            t.found += found
            t.correct += correct
            let total = parsed.total.map { "\($0)" } ?? "-"
            print("BENCH|\(name)|store=\(parsed.store?.name ?? "?")|merchant=\(parsed.merchant ?? "-")|items=\(parsed.lines.count)|sum=\(sum)|total=\(total)|\(balanced ? "BALANCED" : "off")|labels \(found)/\(labels[name]?.count ?? 0) found, \(correct) right")
        }

        print("BENCH misses:\n" + misses.map { "BENCH-MISS|" + $0 }.joined(separator: "\n"))
        func pct(_ a: Int, _ b: Int) -> String { String(format: "%d/%d (%.1f%%)", a, b, Double(a) / Double(max(b, 1)) * 100) }
        print("""
        BENCH SUMMARY \(set)
        BENCH| photos: \(t.photos), avg \(String(format: "%.2f", t.seconds / Double(max(t.photos, 1))))s each
        BENCH| total read:         \(pct(t.withTotal, t.photos))
        BENCH| items add to total: \(pct(t.balanced, t.photos))
        BENCH| any items:          \(pct(t.withItems, t.photos))
        BENCH| store recognised:   \(pct(t.knownStore, t.photos))
        BENCH| labelled lines found:  \(pct(t.found, t.labelled))
        BENCH| read exactly:          \(pct(t.exact, t.found)), mean similarity \(String(format: "%.3f", t.fidelity / Double(max(t.found, 1))))
        BENCH| category right (of found):    \(pct(t.correct, t.found))
        BENCH| category right (of labelled): \(pct(t.correct, t.labelled))
        """)
    }
}
