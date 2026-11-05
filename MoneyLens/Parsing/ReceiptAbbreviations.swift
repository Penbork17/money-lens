import Foundation

/// Point-of-sale abbreviations ("SFGRD" → "safeguard"), loaded from the bundled
/// `receipt_abbreviations.csv`. The same file drives the training-data
/// generator (`Training/expand_variants.py`), so the decoder and the model
/// always agree on what a short form means.
enum ReceiptAbbreviations {
    /// (short, full) pairs in file order, lowercase.
    static let pairs: [(String, String)] = load()

    /// Short forms only, for fast membership checks.
    static let shortForms: Set<String> = Set(pairs.map(\.0))

    private final class BundleToken {}

    private static func load() -> [(String, String)] {
        let bundle = Bundle(for: BundleToken.self)
        guard let url = bundle.url(forResource: "receipt_abbreviations", withExtension: "csv"),
              let text = try? String(contentsOf: url, encoding: .utf8) else {
            assertionFailure("receipt_abbreviations.csv missing from bundle")
            return []
        }
        return parse(text)
    }

    /// Parses `short,full` rows; skips `#` comments, blank lines and the header.
    static func parse(_ text: String) -> [(String, String)] {
        text.split(whereSeparator: \.isNewline).compactMap { raw in
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, !line.hasPrefix("#"), line != "short,full" else { return nil }
            let fields = line.split(separator: ",", maxSplits: 1).map {
                $0.trimmingCharacters(in: .whitespaces).lowercased()
            }
            guard fields.count == 2, !fields[0].isEmpty, !fields[1].isEmpty else { return nil }
            return (fields[0], fields[1])
        }
    }
}
