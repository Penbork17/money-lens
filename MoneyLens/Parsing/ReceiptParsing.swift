import Foundation

protocol ReceiptParsing {
    func parse(lines: [String]) throws -> ParsedReceipt
}

struct ParsedReceipt {
    let merchant: String?
    let lines: [ParsedLineItem]
    let total: Decimal?
}

struct ParsedLineItem {
    let name: String
    let quantity: Decimal
    let unitPrice: Decimal
}

struct RegexReceiptParser: ReceiptParsing {
    let currencyCode: String

    init(currencyCode: String = "PHP") {
        self.currencyCode = currencyCode
    }

    func parse(lines: [String]) throws -> ParsedReceipt {
        let total = detectTotal(in: lines)
        let merchant = detectMerchant(in: lines)
        let candidates = lines.filter(isCandidate)

        if candidates.count > 2 {
            return ParsedReceipt(
                merchant: merchant,
                lines: candidates.compactMap(parseItem),
                total: total
            )
        }

        // Non-itemized (labor, hospital, services): one receipt-level category
        // and total, zero line items. The category is assigned after parsing.
        return ParsedReceipt(merchant: merchant, lines: [], total: total)
    }

    private func detectMerchant(in lines: [String]) -> String? {
        for raw in lines {
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard line.rangeOfCharacter(from: .letters) != nil else { continue }
            let lower = line.lowercased()
            guard !Self.excluded.contains(where: { lower.contains($0) }),
                  !lower.contains("total"), !lower.contains("amount due"),
                  lastAmount(in: line) == nil else { continue }
            return line
        }
        return nil
    }

    private func detectTotal(in lines: [String]) -> Decimal? {
        var total: Decimal?
        for line in lines {
            let lower = line.lowercased()
            guard !lower.contains("subtotal"),
                  lower.contains("total") || lower.contains("amount due"),
                  let amount = lastAmount(in: line) else { continue }
            total = amount
        }
        return total
    }

    private func isCandidate(_ raw: String) -> Bool {
        let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.isEmpty, line.rangeOfCharacter(from: .letters) != nil else { return false }
        let lower = line.lowercased()
        guard !Self.excluded.contains(where: { lower.contains($0) }) else { return false }
        guard !lower.contains("total"), !lower.contains("amount due") else { return false }
        return lastAmount(in: line) != nil
    }

    private func parseItem(_ raw: String) -> ParsedLineItem? {
        let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let fallbackPrice = lastAmount(in: line) else { return nil }

        var quantity = Decimal(1)
        var unitPrice = fallbackPrice
        var name = line

        if let (whole, qty, price) = match(Self.qtyMarkerRegex, in: line) {
            quantity = Decimal(string: qty) ?? 1
            unitPrice = Money.parse(price, currency: currencyCode) ?? fallbackPrice
            name = String(line[..<whole.lowerBound])
        } else if let (whole, qty, price) = match(Self.qtyPlainRegex, in: line) {
            quantity = Decimal(string: qty) ?? 1
            unitPrice = Money.parse(price, currency: currencyCode) ?? fallbackPrice
            name = String(line[..<whole.lowerBound])
        } else if let r = lastAmountRange(in: line) {
            name = String(line[..<r.lowerBound])
        }

        let cleaned = name
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-:."))
        guard !cleaned.isEmpty else { return nil }
        return ParsedLineItem(name: cleaned, quantity: quantity, unitPrice: unitPrice)
    }

    private func match(_ regex: NSRegularExpression, in line: String) -> (Range<String.Index>, String, String)? {
        guard let m = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
              let whole = Range(m.range, in: line),
              let q = Range(m.range(at: 1), in: line),
              let p = Range(m.range(at: 2), in: line) else { return nil }
        return (whole, String(line[q]), String(line[p]))
    }

    private func lastAmount(in line: String) -> Decimal? {
        guard let r = lastAmountRange(in: line) else { return nil }
        return Money.parse(String(line[r]), currency: currencyCode)
    }

    private func lastAmountRange(in line: String) -> Range<String.Index>? {
        guard let last = Self.amountRegex.matches(in: line, range: NSRange(line.startIndex..., in: line)).last,
              let range = Range(last.range, in: line) else { return nil }
        return range
    }

    private static let excluded = ["vat", "subtotal", "cash", "change", "discount", "tendered"]
    private static let amountRegex = try! NSRegularExpression(pattern: #"\d[\d,]*(?:\.\d{1,2})?"#)
    private static let qtyMarkerRegex = try! NSRegularExpression(pattern: #"(\d+)\s*[xX@]\s*(\d[\d,]*(?:\.\d{1,2})?)"#)
    private static let qtyPlainRegex = try! NSRegularExpression(pattern: #"\b(\d+)\s+(\d[\d,]*(?:\.\d{1,2})?)\s*$"#)
}
