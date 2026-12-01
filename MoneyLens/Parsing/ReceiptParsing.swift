import Foundation

protocol ReceiptParsing {
    func parse(lines: [String]) throws -> ParsedReceipt
}

struct ParsedReceipt {
    let merchant: String?
    let lines: [ParsedLineItem]
    let total: Decimal?
    /// The known chain this receipt came from, if its header names one.
    var store: Merchant? = nil
}

struct ParsedLineItem {
    var name: String
    let quantity: Decimal
    let unitPrice: Decimal
    /// The name exactly as printed, before decoding.
    var printedText: String? = nil
}

struct RegexReceiptParser: ReceiptParsing {
    let currencyCode: String
    /// Stores the user taught the app, checked before the built-in directory.
    let learnedStores: [Merchant]

    init(currencyCode: String = "PHP", learnedStores: [Merchant] = []) {
        self.currencyCode = currencyCode
        self.learnedStores = learnedStores
    }

    func parse(lines: [String]) throws -> ParsedReceipt {
        let merged = mergeSplitNameAndPrice(attachDetailLines(lines.map(Self.cleanLine)))
        // A known chain wins over the first header line, which is often the
        // operating company ("GOLDEN ARCHES DEVELOPMENT CORP" → McDonald's).
        let known = MerchantDirectory.find(in: merged, learned: learnedStores)
        let merchant = known?.name ?? detectMerchant(in: merged)
        let candidates = merged.filter(isCandidate)
        let store = Self.inferStore(known: known, merchant: merchant, lines: merged, items: candidates)

        // Any line with a name and a price is an item — even a single one.
        // (Fee/tax rows are already filtered out by `matchesNoise`.) Treating a
        // receipt as non-itemized only when no such line exists avoids silently
        // dropping the item list of short receipts, the app's whole point.
        if !candidates.isEmpty {
            let sells = store.map { Self.categoriesSold(by: $0.kind) } ?? []
            let items = candidates.compactMap(parseItem).map { item in
                // Short forms the table doesn't know, read against the catalog
                // with what this store sells in mind.
                let medical = store?.kind == .pharmacy
                    || ClassifierService.looksLikeMedicine(item.printedText ?? item.name, decoded: item.name, store: store?.kind)
                var decoded = item
                decoded.name = WordDecoder.decode(item.name, categories: sells, medical: medical,
                                                  printedLength: item.printedText?.count ?? 0)
                return decoded
            }
            let sum = items.reduce(Decimal(0)) { $0 + $1.unitPrice * $1.quantity }
            return ParsedReceipt(
                merchant: merchant,
                lines: items,
                total: detectTotal(in: merged, itemSum: sum),
                store: store
            )
        }

        // Non-itemized (labor, hospital, services): one receipt-level category
        // and total, zero line items. The category is assigned after parsing.
        return ParsedReceipt(merchant: merchant, lines: [], total: detectTotal(in: merged, itemSum: nil), store: store)
    }

    // MARK: - Line cleanup

    /// Repairs what OCR and POS layouts do to the price column, so the price
    /// is the last thing on the line:
    /// - VAT flags after the amount: "406.00T", "26.00 V", "59.75 VE"
    ///   (V vatable, T taxable, X/E exempt, Z zero-rated; OCR reads T as "Г");
    /// - a split or misread decimal point: "495. 25", "138 00T", "63,50", "59 OOT".
    static func cleanLine(_ raw: String) -> String {
        var line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        // "Php200.00", "P39.00", "₱ 85.00": the currency is not part of the
        // name ("Pho" is OCR for Php).
        line = line.replacingOccurrences(
            of: #"(?<![A-Za-z])(?:php|pho|₱|p)\s?(?=\d[\d,]*\.\d{2}\b)"#, with: "",
            options: [.regularExpression, .caseInsensitive])
        let flag = #"(?:\s*(?:[TVXZEГ]|VE|VZ|NV)\*?)"#
        // "59 OOT" → "59 00T": letter O for zero, only in the final cents.
        line = line.replacingOccurrences(
            of: #"(\d[.,\s])[Oo]{2}(?=\s*[A-Za-zГ]{0,2}\*?$)"#, with: "$100", options: .regularExpression)
        // "495. 25T", "138 00T": a lost or spaced decimal point before a flag.
        line = line.replacingOccurrences(
            of: #"(\d)(?:\.\s+|\s+)(\d{2})(?=\#(flag)$)"#, with: "$1.$2", options: .regularExpression)
        line = line.replacingOccurrences(
            of: #"(\d)\.\s+(\d{2})$"#, with: "$1.$2", options: .regularExpression)
        // "63,50" (European-style cents) when no other decimal follows.
        line = line.replacingOccurrences(
            of: #"(?<![\d,])(\d{1,4}),(\d{2})(?=\#(flag)?$)"#, with: "$1.$2", options: .regularExpression)
        // Drop the flag itself.
        line = line.replacingOccurrences(
            of: #"(\d\.\d{2})\#(flag)$"#, with: "$1", options: .regularExpression)
        return line
    }

    /// Some terminals (Mercury Drug, many Toshiba POS) print each item on two
    /// lines: the name with its line total, then the barcode with
    /// "quantity @ unit price". The detail line becomes the item's unit-price
    /// marker; a barcode line that can't be read is dropped so it never ends
    /// up in an item name.
    private func attachDetailLines(_ lines: [String]) -> [String] {
        var out: [String] = []
        for line in lines {
            let ns = line as NSString
            // "6.3291 @ 31.60" under "Petron XTRA ADVANCE 200.00": litres (or
            // kilos, or a count) at a unit price. A whole count that explains
            // the line total becomes its unit price; a measured amount
            // (6.3291 L) leaves the item at its printed total.
            // Only under an item that already has its total; under a bare name
            // ("CLEAR SHMPOO COMPLET" / "1 @ 279.00") it is that name's price.
            if let detail = Self.measureDetailRegex.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)),
               let previous = out.last, let range = lastPriceRange(in: previous),
               previous[..<range.lowerBound].contains(where: \.isLetter) {
                if !previous.contains("@"),
                   let count = Int(ns.substring(with: detail.range(at: 1))),
                   let unit = Money.parse(ns.substring(with: detail.range(at: 2)), currency: currencyCode),
                   let total = Money.parse(String(previous[range]), currency: currencyCode),
                   Decimal(count) * unit == total {
                    out[out.count - 1] = previous[..<range.lowerBound] + "@" + ns.substring(with: detail.range(at: 2)) + " " + previous[range]
                }
                continue
            }
            // "ALL 1.6L LARGE @P55.00ea" under "2 338 CANISTER STUFF EM 110.00":
            // the rest of the name and the unit price, wrapped to a new line.
            if let wrap = Self.wrappedUnitRegex.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)),
               let previous = out.last, let range = lastPriceRange(in: previous), !previous.contains("@"),
               previous[..<range.lowerBound].contains(where: \.isLetter) {
                let rest = ns.substring(with: wrap.range(at: 1)).trimmingCharacters(in: .whitespaces)
                let unit = ns.substring(with: wrap.range(at: 2))
                out[out.count - 1] = previous[..<range.lowerBound] + rest + " @" + unit + " " + previous[range]
                continue
            }
            guard let match = Self.barcodeDetailRegex.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) else {
                out.append(line)
                continue
            }
            let unit = match.range(at: 2).location != NSNotFound ? ns.substring(with: match.range(at: 2)) : nil
            if let unit, let previous = out.last, lastPriceRange(in: previous) != nil,
               let range = lastPriceRange(in: previous), !previous.contains("@") {
                out[out.count - 1] = previous[..<range.lowerBound] + "@" + unit + " " + previous[range]
            }
        }
        return out
    }

    /// "6.3291 @ 31.60", "2 x 34.50", "1.25 kg @ 120.00": a measure and a
    /// unit price, with no name.
    private static let measureDetailRegex = try! NSRegularExpression(
        pattern: #"^(\d+(?:\.\d+)?)\s*(?:l|ltr|liters?|litres?|kg|g|pcs?)?\s*[@x×]\s*(\d[\d,]*\.\d{2})$"#,
        options: .caseInsensitive)

    /// A wrapped name tail ending in a unit price, with no line total.
    private static let wrappedUnitRegex = try! NSRegularExpression(
        pattern: #"^([^@]*?)\s*@\s*(?:P|PHP|₱)?\s*(\d[\d,]*\.\d{2})\s*(?:ea|each)$"#, options: .caseInsensitive)

    /// A barcode (8+ digits), optionally followed by "qty @ unit price". OCR
    /// reads the "@" as ₴, ₽, е or 8 on thermal paper.
    private static let barcodeDetailRegex = try! NSRegularExpression(
        pattern: #"^\d{8,14}(?:\s+(\d{1,3})\s*[@₴₽еe8]\s*(\d[\d,]*\.\d{2}))?\b.*$"#)

    // MARK: - Line joining

    /// Many terminals print the item name in the left column and its amount in the
    /// right column. Vision (or the terminal's layout) can surface those as two
    /// separate lines: a name row followed by a bare amount. Reattach the amount
    /// to its name so the line becomes parseable, without swallowing prose headers.
    private func mergeSplitNameAndPrice(_ lines: [String]) -> [String] {
        var out: [String] = []
        var index = 0
        while index < lines.count {
            let line = lines[index].trimmingCharacters(in: .whitespacesAndNewlines)
            if index + 1 < lines.count,
               isNameRow(line),
               let amountLine = loneAmountText(lines[index + 1]) {
                out.append(line + " " + amountLine)
                index += 2
            } else if index + 1 < lines.count,
                      let detail = quantityPriceRow(lines[index + 1]),
                      looksLikeItemName(line) {
                // "Chipsy Potato Sticks 50g" / "PC 35.00 70.00": the name, then
                // a row with the quantity, unit price and line total.
                out.append(detail.quantity + " " + line + (detail.unit.map { " @" + $0 } ?? "") + " " + detail.total)
                index += 2
            } else {
                out.append(line)
                index += 1
            }
        }
        return out
    }

    /// A row that reads like an item name awaiting its amount: has words, isn't a
    /// tax/fee/payment label, carries no price yet, and either leads with a
    /// quantity or contains a glued alphanumeric product code ("SkyFlakes",
    /// "WhiteBreadRS"). Plain headers such as "BDO ATM" are rejected.
    private func isNameRow(_ line: String) -> Bool {
        guard line.filter({ $0.isLetter }).count >= 2, !matchesNoise(line),
              lastPriceRange(in: line) == nil, loneAmount(line) == nil else { return false }
        if Self.leadingQtyRowRegex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) != nil {
            return true
        }
        return line.range(of: #"[A-Za-z]+\d|\d+[A-Za-z]"#, options: .regularExpression) != nil
    }

    /// "PC 35.00 70.00", "1 PC 85.00", "26.75": a row holding only an
    /// optional quantity and unit, then one or two amounts.
    private func quantityPriceRow(_ raw: String) -> (quantity: String, unit: String?, total: String)? {
        let line = raw.trimmingCharacters(in: .whitespaces)
        let ns = line as NSString
        guard let m = Self.quantityPriceRowRegex.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) else { return nil }
        func group(_ i: Int) -> String? { m.range(at: i).location == NSNotFound ? nil : ns.substring(with: m.range(at: i)) }
        guard let first = group(3) else { return nil }
        // A bare amount is too weak a signal ("BDO ATM" / "689.75" is a
        // payment); `isNameRow` handles that case more strictly.
        guard group(1) != nil || group(2) != nil || group(4) != nil else { return nil }
        let quantity = group(1) ?? "1"
        if let second = group(4) { return (quantity, first, second) }
        return (quantity, nil, first)
    }

    private static let quantityPriceRowRegex = try! NSRegularExpression(
        pattern: #"^(?:(\d{1,3})(?=\s|[A-Za-z@])\s*)?(pcs?|pk|ea|x|@)?\s*(\d[\d,]*\.\d{2})(?:\s+(\d[\d,]*\.\d{2}))?$"#,
        options: .caseInsensitive)

    /// Looser than `isNameRow`, for when the next row is clearly the item's
    /// quantity and price: words, no price, not a summary line.
    private func looksLikeItemName(_ line: String) -> Bool {
        line.filter({ $0.isLetter }).count >= 3 && !matchesNoise(line)
            && lastPriceRange(in: line) == nil && quantityPriceRow(line) == nil
    }

    // MARK: - Line classification

    /// A line is an item only if it ends in a two-decimal amount (the price
    /// column) and is not a tax/fee/payment summary line. Receipts print money
    /// with two decimals, so requiring that rejects TINs, phone numbers, OR /
    /// invoice numbers and other digit-only metadata without needing to know
    /// every layout.
    private func isCandidate(_ raw: String) -> Bool {
        let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard line.filter({ $0.isLetter }).count >= 2, !matchesNoise(line),
              loneAmount(line) == nil else { return false }
        guard let priceRange = lastPriceRange(in: line) else { return false }
        return line[line.startIndex..<priceRange.lowerBound].filter { $0.isLetter }.count >= 2
    }

    private func detectMerchant(in lines: [String]) -> String? {
        for raw in lines {
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard line.filter({ $0.isLetter }).count >= 2, !matchesNoise(line),
                  lastPriceRange(in: line) == nil else { continue }
            return Self.merchantName(line)
        }
        return nil
    }

    /// Tidies a store name: title-cases all-caps names and splits a glued one
    /// ("savemoreMARKET" → "Savemore Market").
    static func merchantName(_ input: String) -> String {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let letters = trimmed.filter { $0.isLetter }
        guard !trimmed.isEmpty, !letters.isEmpty else { return trimmed }
        // Receipts print store names in capitals; show them the way people
        // write them ("ALING NENA'S CARINDERIA" → "Aling Nena's Carinderia"),
        // keeping short acronyms such as "SM" or "JB" as they are.
        if letters == letters.uppercased() {
            return trimmed.split(separator: " ").map { word -> String in
                let wordLetters = word.filter(\.isLetter)
                guard wordLetters.count > 2 else { return String(word) }
                return word.prefix(1).uppercased() + word.dropFirst().lowercased()
            }.joined(separator: " ")
        }
        guard !trimmed.contains(" ") else { return trimmed }
        let split = trimmed.replacingOccurrences(
            of: #"(?<=[a-z0-9])(?=[A-Z])"#, with: " ", options: .regularExpression)
        return displayName(split)
    }

    /// The printed total. Several lines can claim it ("TOTAL", "Take-Out
    /// Total", the VAT summary's "Total"), and OCR can misread one of them
    /// (39.00 as 39.20), so when the items are known the candidate that equals
    /// their sum wins. Otherwise the last plain total line is used.
    private func detectTotal(in lines: [String], itemSum: Decimal?) -> Decimal? {
        var total: Decimal?
        var candidates: [Decimal] = []
        for (index, raw) in lines.enumerated() {
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            let lower = line.lowercased()
            guard !lower.contains("subtotal"), !lower.contains("sub total"),
                  Self.totalKeywords.contains(where: { lower.contains($0) }) else { continue }
            let amounts = allAmounts(in: line)
            candidates += amounts
            // OCR can merge the label column: "TOTAL AMOUNT TO BE PAID Cash
            // Tendered Change 200.00 200.00 0.00". Amounts follow the labels'
            // order, so a total named first owns the first amount.
            if let first = amounts.first, amounts.count > 1, Self.leadsWithTotal(lower) {
                total = first
                continue
            }
            // "TOTAL PAYMENT 1900.00" is the cash handed over, not the bill.
            guard !Self.notTheTotal.contains(where: { lower.contains($0) }) else { continue }
            if let amount = lastAmount(in: line) {
                total = amount
            } else if let amount = adjacentLoneAmount(index, in: lines) {
                // The label and amount landed on separate lines — common when
                // Vision reads the right-aligned amount column on its own.
                total = amount
                candidates.append(amount)
            }
        }
        if let itemSum, itemSum > 0, total != itemSum, candidates.contains(itemSum) {
            return itemSum
        }
        return total
    }

    /// Money amounts on a line, in order, including whole pesos after a
    /// currency mark ("TOTAL P39").
    private func allAmounts(in line: String) -> [Decimal] {
        let ns = line as NSString
        return Self.anyAmountRegex.matches(in: line, range: NSRange(location: 0, length: ns.length)).compactMap {
            let group = $0.range(at: 1).location != NSNotFound ? 1 : 2
            return Money.parse(ns.substring(with: $0.range(at: group)), currency: currencyCode)
        }
    }

    private static let anyAmountRegex = try! NSRegularExpression(
        pattern: #"(?:(?<![\d.,])(\d[\d,]*\.\d{2})(?![\d])|(?<![A-Za-z])(?:php|p|₱)\s?(\d{1,6})(?![\d.,]))"#,
        options: .caseInsensitive)

    /// The line starts with a total label, before any payment label.
    static func leadsWithTotal(_ lower: String) -> Bool {
        guard let totalAt = lower.range(of: "total")?.lowerBound else { return false }
        let payment = notTheTotal.compactMap { lower.range(of: $0)?.lowerBound }.min()
        return payment.map { totalAt < $0 } ?? false
    }

    /// The amount immediately below (preferred) or above a label-only line, if
    /// that neighbouring line is just a money amount.
    private func adjacentLoneAmount(_ index: Int, in lines: [String]) -> Decimal? {
        for neighbor in [index + 1, index - 1] {
            guard lines.indices.contains(neighbor), let amount = loneAmount(lines[neighbor]) else { continue }
            return amount
        }
        return nil
    }

    /// A line that is nothing but a money amount, optionally prefixed by a
    /// currency token ("PHP 689.75", "₱1,234.50"). Requires a decimal point or
    /// thousands separator so an integer receipt number isn't read as a total.
    private func loneAmount(_ raw: String) -> Decimal? {
        guard let text = loneAmountText(raw) else { return nil }
        return Money.parse(text, currency: currencyCode)
    }

    private func loneAmountText(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let stripped = trimmed.replacingOccurrences(
            of: #"^(?:php|usd|p|₱|\$)\s*"#, with: "", options: [.regularExpression, .caseInsensitive])
        guard !stripped.isEmpty,
              stripped.rangeOfCharacter(from: .letters) == nil,
              stripped.contains(".") || stripped.contains(",") else { return nil }
        return stripped
    }

    /// The store the receipt came from, or what kind of store it must be:
    /// - an unknown store that prints "Dine In", "Table 4" or "Guest Count"
    ///   is a restaurant, and so is a food order delivered by a ride or
    ///   delivery platform (a Pizza Hut receipt marked "Grab");
    /// - an unknown store whose items are mostly medicines is a pharmacy.
    static func inferStore(known: Merchant?, merchant: String?, lines: [String], items: [String]) -> Merchant? {
        let restaurant = looksLikeRestaurant(lines)
        if let known {
            guard restaurant, [.transport, .online].contains(known.kind) else { return known }
            return Merchant(name: merchant ?? known.name, kind: .restaurant, aliases: [])
        }
        if restaurant { return Merchant(name: merchant ?? "", kind: .restaurant, aliases: []) }
        let medicines = items.filter { ClassifierService.looksLikeMedicine($0, decoded: "", store: nil) }
        if items.count >= 2, medicines.count * 2 >= items.count {
            return Merchant(name: merchant ?? "", kind: .pharmacy, aliases: [])
        }
        return nil
    }

    /// What a kind of store mostly sells, to prefer those words when decoding.
    static func categoriesSold(by kind: Merchant.Kind) -> Set<CategoryID> {
        switch kind {
        case .supermarket, .convenience: [.groceries, .produce, .household, .essentials]
        case .pharmacy: [.health, .essentials]
        case .department: [.shopping, .household, .essentials, .electronics]
        case .beauty: [.essentials]
        default:
            Set([Merchant(name: "", kind: kind, aliases: []).fallback].compactMap { $0 })
        }
    }

    /// Lines only restaurant receipts print.
    static func looksLikeRestaurant(_ lines: [String]) -> Bool {
        lines.contains { line in
            restaurantMarker.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) != nil
        }
    }

    private static let restaurantMarker = try! NSRegularExpression(
        pattern: #"\b(?:dine[\s-]?in|take[\s-]?out|for\s+here|table\s*(?:no\.?|:|\x23)?\s*\d|service\s*ch(?:a?r)?ge?|svc\.?\s*chg|s\.?c\.?\s*\(?10\s*%|(?:cust(?:omer)?|guest|pax)\s*count|no\.?\s*of\s*guests?|server\s*:)"#,
        options: .caseInsensitive)

    // MARK: - Item parsing

    private func parseItem(_ raw: String) -> ParsedLineItem? {
        let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let priceRange = lastPriceRange(in: line),
              let price = Money.parse(String(line[priceRange]), currency: currencyCode) else { return nil }

        // A zero-priced line is a summary ("Change 0.00") or a voided item,
        // not a purchase; free items say so ("FREE Camote Fries").
        guard price > 0 || line.lowercased().contains("free") else { return nil }

        var name = String(line[line.startIndex..<priceRange.lowerBound])
        var quantity = Decimal(1)
        var unitPrice = price

        // "1 BFF SSF BBQ 206.00 206.00": price and total columns. The first
        // amount is the unit price. OCR can split it ("53 1.00" for 53.00), so
        // any number fragments right before the total are column residue too.
        if let m = firstMatch(Self.priceColumnRegex, in: name) {
            // With fragments the real unit price is unknown: keep the total.
            let split = name[m.whole].trimmingCharacters(in: .whitespaces).contains(" ")
            if !split, let unit = Money.parse(m.value, currency: currencyCode), unit > 0,
               integralQuotient(price, unit) != nil {
                unitPrice = unit
            }
            name.removeSubrange(m.whole)
        }

        // "@33.50" / "$34.50": the printed marker is the unit price (the trailing
        // amount on the line is the extended line total).
        if let m = firstMatch(Self.unitPriceRegex, in: name),
           let unit = Money.parse(m.value, currency: currencyCode) {
            unitPrice = unit
            name.removeSubrange(m.whole)
        }

        if let m = firstMatch(Self.leadingQtyRegex, in: name) {
            quantity = Decimal(string: m.value) ?? 1
            name.removeSubrange(m.whole)
        } else if let m = firstMatch(Self.qtyMarkerRegex, in: name) {
            // "Rice 2 x" / "Milk 1 @": quantity before a trailing multiplier marker.
            quantity = Decimal(string: m.value) ?? 1
            name.removeSubrange(m.whole)
        } else if let m = firstMatch(Self.trailingQtyRegex, in: name),
                  let value = Int(m.value), (1...99).contains(value) {
            // "Rice 2 ...": quantity trails the name column. Capped at two
            // digits so a product number (e.g. "Vitamin C 500") stays in the name.
            quantity = Decimal(value)
            name.removeSubrange(m.whole)
        }

        // When a unit price is printed but no quantity, recover it from the line
        // total (100.50 / 33.50 = 3) so the dashboard math stays honest.
        if unitPrice != price, let derived = integralQuotient(price, unitPrice), derived >= 1 {
            quantity = derived
        }

        // Decode twice: the first pass catches mixed-case glued forms ("McDo"),
        // the split exposes whole words inside longer runs ("NissinEggnogReg130"
        // → "Nissin Eggnog Reg 130"), the second pass decodes those.
        let printed = name.trimmingCharacters(in: .whitespaces)
        let decoded = Self.expandShortcuts(Self.splitConcatenated(Self.expandShortcuts(name)))
        name = Self.displayName(Self.tidy(decoded))
        guard name.filter({ $0.isLetter }).count >= 2 else { return nil }
        return ParsedLineItem(name: name, quantity: quantity, unitPrice: unitPrice, printedText: printed)
    }

    private func integralQuotient(_ total: Decimal, _ unit: Decimal) -> Decimal? {
        guard unit != 0 else { return nil }
        var quotient = total / unit
        var rounded = Decimal()
        NSDecimalRound(&rounded, &quotient, 0, .plain)
        return rounded * unit == total ? rounded : nil
    }

    /// Decodes common point-of-sale abbreviations so the item reads naturally and
    /// the categorizer sees real words ("CKN MCDO" → "chicken mcdonald").
    static func expandShortcuts(_ input: String) -> String {
        var text = input
        for (regex, template) in shortcutPatterns {
            text = regex.stringByReplacingMatches(
                in: text, range: NSRange(text.startIndex..., in: text), withTemplate: template)
        }
        return text
    }

    /// Inserts spaces inside glued POS tokens ("SkyFlakes" → "Sky Flakes",
    /// "NissinEggnogReg130" → "Nissin Eggnog Reg 130") so abbreviation decoding
    /// and the categorizer get whole words, regardless of token length. Runs the
    /// case/number split, then a dictionary split for runs that stay glued.
    static func splitConcatenated(_ input: String) -> String {
        input
            .split(separator: " ")
            .map { splitCamelToken(String($0)) }
            .joined(separator: " ")
            .split(separator: " ")
            .map { segmentGlued(String($0)) }
            .joined(separator: " ")
    }

    /// Splits one glued POS token at case and letter/digit boundaries
    /// ("BFrshSwtSour450g" → "BFrsh Swt Sour 450 g"), then re-joins adjacent
    /// pieces that together form a known short form, so brand codes written in
    /// mixed case survive ("JnJ", "BFrsh", "H&S", "McDo").
    static func splitCamelToken(_ token: String) -> String {
        let ns = token as NSString
        var pieces = camelPieceRegex
            .matches(in: token, range: NSRange(location: 0, length: ns.length))
            .map { ns.substring(with: $0.range) }
        guard pieces.count > 1 else { return token }

        var merged: [String] = []
        var index = 0
        while index < pieces.count {
            var taken = 1
            for length in stride(from: min(3, pieces.count - index), through: 2, by: -1) {
                let run = pieces[index..<(index + length)].joined()
                if mergeableWords.contains(run.lowercased()) {
                    taken = length
                    break
                }
            }
            merged.append(pieces[index..<(index + taken)].joined())
            index += taken
        }
        pieces = merged

        // Punctuation stays glued to its neighbours ("Pic-A", "600@82").
        var out = ""
        var previousWasPunct = true
        for piece in pieces {
            let isPunct = piece.unicodeScalars.allSatisfy { !CharacterSet.alphanumerics.contains($0) }
            if !out.isEmpty, !isPunct, !previousWasPunct { out += " " }
            out += piece
            previousWasPunct = isPunct
        }
        return out
    }

    /// A number with its size unit kept attached ("450g", "355mL", so
    /// ItemKey.normalize can strip it), an uppercase run not followed by
    /// lowercase ("JD" in "JDwbry" yields "J"), a capitalized or lowercase word,
    /// or punctuation.
    private static let camelPieceRegex = try! NSRegularExpression(
        pattern: #"\d+(?:\.\d+)?(?:(?i:kg|ml|pcs|pc|oz|l|g)(?![a-z]))?|[A-Z]+(?![a-z])|[A-Z]?[a-z]+|[^A-Za-z\d]+"#)

    /// Runs of pieces that should be read as one word when found glued.
    private static let mergeableWords: Set<String> = ReceiptAbbreviations.shortForms.union([
        "mcdonald", "mcdonalds", "mcnuggets", "mcchicken", "mcfloat", "mcflurry",
        "mcsavers", "chickenjoy", "yumburger", "iphone", "ipad",
    ])

    /// Splits a run still glued after case/number splitting, but only when it
    /// breaks entirely into known words ("nissineggnogreg" → "nissin eggnog
    /// reg"). All-or-nothing: an unknown fragment leaves the token untouched, so
    /// ordinary words are never chopped up.
    static func segmentGlued(_ token: String) -> String {
        let lowered = token.lowercased()
        guard lowered.count >= 6, lowered.allSatisfy({ $0.isLetter }),
              !segmentationWords.contains(lowered) else { return token }
        guard let parts = greedySegment(Array(lowered)), parts.count >= 2 else { return token }
        return parts.joined(separator: " ")
    }

    /// Fewest-piece decomposition over the known-word set, or nil if the run has
    /// no full decomposition. Tries longer pieces first so brand words win over
    /// abbreviations.
    private static func greedySegment(_ characters: [Character]) -> [String]? {
        var memo: [Int: [String]?] = [:]
        func solve(_ index: Int) -> [String]? {
            if index == characters.count { return [] }
            if let cached = memo[index] { return cached }
            var best: [String]?
            var length = min(Self.maxSegmentWordLength, characters.count - index)
            while length >= 1 {
                let piece = String(characters[index..<(index + length)])
                if segmentationWords.contains(piece), let rest = solve(index + length),
                   best == nil || rest.count + 1 < best!.count {
                    best = [piece] + rest
                }
                length -= 1
            }
            memo[index] = best
            return best
        }
        return solve(0)
    }

    private static let maxSegmentWordLength = 12

    /// Words the glued-token splitter may use: brands, POS abbreviations, and
    /// common receipt nouns. Built once from the shared lexicon.
    private static let segmentationWords: Set<String> = {
        var set = Set<String>()
        func add(_ phrase: String) {
            for word in phrase.lowercased().split(whereSeparator: { !$0.isLetter })
            where word.count >= 3 {
                set.insert(String(word))
            }
        }
        ReceiptLexicon.words.forEach(add)
        for (short, full) in shortcuts { add(short); add(full) }
        commonReceiptWords.forEach(add)
        return set
    }()

    private static let commonReceiptWords: [String] = [
        "rice", "milk", "egg", "eggs", "bread", "noodles", "tea", "green",
        "regular", "large", "small", "can", "bottle", "pack", "cheese", "cake",
        "chicken", "pork", "beef", "fish", "water", "juice", "soap", "shampoo",
        "toothpaste", "detergent", "sugar", "salt", "flour", "oil", "sauce",
        "vinegar", "coffee", "chocolate", "vanilla", "strawberry", "mango",
        "apple", "banana", "potato", "carrot", "onion", "garlic", "eggnog",
        "crispy", "burger", "nuggets", "wings", "pizza", "sandwich", "spaghetti",
        "meal", "drink", "beverage", "plate", "medium", "extra", "pieces",
        "piece", "vitamin", "battery", "charger", "headset", "earphones",
        "vegetable", "crackers", "biscuit", "cereal", "tuna", "sardines",
        "canned", "powder", "cream", "fresh", "frozen", "instant", "cooking",
        "soy", "corned", "peanut", "butter", "evaporated", "condensed",
        "fabric", "conditioner", "dishwashing", "garbage", "trash", "toilet",
        "paper", "sanitary", "diaper", "lotion", "tissue", "haircut", "laundry",
        "prepaid", "gasoline", "parking", "thigh", "breast", "fillet",
        "drumstick", "liempo", "steak",
    ]

    /// Drops a trailing item/SKU code and collapses stray separators left over
    /// from decoding, so "Bread 0012" reads as "Bread".
    static func tidy(_ input: String) -> String {
        var text = input.replacingOccurrences(of: #"\s+\d{3,}\s*$"#, with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: #"\s{2,}"#, with: " ", options: .regularExpression)
        return text.trimmingCharacters(in: CharacterSet(charactersIn: "-:.·•*#&+ "))
    }

    /// Human-readable form for display: strips a leftover package size and
    /// title-cases the words, with preferred spellings for common brands.
    static func displayName(_ input: String) -> String {
        let withoutSize = input.replacingOccurrences(
            of: #"\s*\d+\s*(?:pcs?|pc|kg|mg|g|ml|l|oz)\b"#,
            with: "",
            options: [.regularExpression, .caseInsensitive]
        )
        return withoutSize.split(separator: " ").map { word -> String in
            let lower = word.lowercased()
            if let fixed = properNouns[lower] { return fixed }
            guard let first = word.first else { return "" }
            return first.uppercased() + word.dropFirst().lowercased()
        }.joined(separator: " ")
    }

    private static let properNouns: [String: String] = [
        "mcdonald": "McDonald", "mcdonalds": "McDonald's", "jollibee": "Jollibee",
        "chowking": "Chowking", "greenwich": "Greenwich", "shakeys": "Shakey's",
        "starbucks": "Starbucks", "coke": "Coke", "iphone": "iPhone",
        "skyflakes": "Skyflakes", "sky": "Sky",
    ]

    // MARK: - Helpers

    private func matchesNoise(_ line: String) -> Bool {
        guard Self.noiseRegex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) != nil else {
            return false
        }
        // Some payment words are also brands: "MAYA ORIGINAL HOTCAKE",
        // "TENDER CARE BODY WASH", "GREETING CARD". With them removed, a
        // product line still has words of its own and nothing else noisy.
        let stripped = line.replacingOccurrences(of: Self.brandLikeNoise, with: " ",
                                                 options: [.regularExpression, .caseInsensitive])
        guard stripped != line else { return true }
        let words = stripped.split(whereSeparator: { !$0.isLetter }).filter { $0.count >= 3 }
        let stillNoise = Self.noiseRegex.firstMatch(in: stripped, range: NSRange(stripped.startIndex..., in: stripped)) != nil
        return stillNoise || words.count < 2
    }

    private func lastAmount(in line: String) -> Decimal? {
        guard let range = lastRange(Self.amountRegex, in: line) else { return nil }
        return Money.parse(String(line[range]), currency: currencyCode)
    }

    /// Range of the trailing two-decimal price (the last thing on the line).
    private func lastPriceRange(in line: String) -> Range<String.Index>? {
        firstMatch(Self.priceAtEndRegex, in: line)?.whole
    }

    /// First match's whole range plus the value of capture `group` (default 1).
    private func firstMatch(
        _ regex: NSRegularExpression,
        in string: String,
        group: Int = 1
    ) -> (whole: Range<String.Index>, value: String)? {
        guard let match = regex.firstMatch(in: string, range: NSRange(string.startIndex..., in: string)),
              let whole = Range(match.range, in: string) else { return nil }
        let value = group < match.numberOfRanges
            ? Range(match.range(at: group), in: string).map { String(string[$0]) } ?? ""
            : ""
        return (whole, value)
    }

    private func lastRange(_ regex: NSRegularExpression, in string: String) -> Range<String.Index>? {
        guard let match = regex.matches(in: string, range: NSRange(string.startIndex..., in: string)).last,
              let range = Range(match.range, in: string) else { return nil }
        return range
    }

    // MARK: - Patterns

    private static let totalKeywords = ["total", "amount due", "balance due"]
    private static let notTheTotal = [
        "payment", "tender", "paid", "cash", "change", "discount", "savings",
        "qty", "item", "points",
    ]

    /// Price-bearing summary lines: taxes, fees, discounts, payments, totals.
    /// Metadata without a price (TIN, address, phone) is already rejected by the
    /// two-decimal price requirement, so it is intentionally absent here.
    private static let noiseWords: [String] = [
        "total", "subtotal", "sub total", "sub-total", "amount", "amount due",
        "balance", "balance due", "outstanding",
        "change", "cash", "tendered", "tender", "paid", "payment", "credit",
        "debit", "card", "visa", "mastercard", "gcash", "maya", "paymaya",
        "approved", "deposit", "rounding", "round off", "rounded", "tip",
        "adjustment", "savings", "points", "earned",
        "vat", "vatable", "exempt", "zero rated", "tax", "gst",
        "service charge", "service fee", "service chg", "srvc chg", "surcharge",
        "delivery fee", "delivery", "packaging", "convenience", "platform fee",
        "handling", "processing", "booking fee", "bag charge", "eco bag",
        "carrier bag", "rider",
        "discount", "senior", "pwd",
        "net", "gross", "less", "sales",
        "qty", "quantity", "item count", "items sold", "no of items",
        "bagger", "cashier", "invoice", "receipt", "order", "authcode", "auth",
        "customer", "cust", "address", "terminal", "pos", "min", "trans",
        "void", "voided", "cancelled", "refund",
    ]

    /// Noise words that are also product or brand words.
    private static let brandLikeNoise = #"\b(?:maya|tender|card|points|savings)\b"#

    private static let noiseRegex = try! NSRegularExpression(
        pattern: "\\b(" + noiseWords
            .map { NSRegularExpression.escapedPattern(for: $0) }
            .joined(separator: "|") + ")\\b",
        options: [.caseInsensitive]
    )

    /// Point-of-sale abbreviations → full words (word-bounded, case-insensitive),
    /// shared with the training-data generator via receipt_abbreviations.csv.
    private static var shortcuts: [(String, String)] { ReceiptAbbreviations.pairs }

    /// One compiled pattern per short form, built once.
    private static let shortcutPatterns: [(NSRegularExpression, String)] = ReceiptAbbreviations.pairs.map {
        let pattern = #"(?<![\p{L}\d])"# + NSRegularExpression.escapedPattern(for: $0.0) + #"(?![\p{L}\d])"#
        return (try! NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
                NSRegularExpression.escapedTemplate(for: $0.1))
    }

    /// A unit-price column before the line total, with any stray number
    /// fragments: " 160.00", " 53 1.00".
    private static let priceColumnRegex = try! NSRegularExpression(
        pattern: #"(?:\s+\d{1,5})*\s+(\d[\d,]*\.\d{2})\s*$"#)

    private static let amountRegex = try! NSRegularExpression(pattern: #"\d[\d,]*(?:\.\d{1,2})?"#)
    /// The trailing two-decimal price.
    private static let priceAtEndRegex = try! NSRegularExpression(pattern: #"(\d[\d,]*\.\d{2})\s*$"#)
    /// A unit-price marker followed by its amount: "@33.50", "$34.50", "*50.00".
    private static let unitPriceRegex = try! NSRegularExpression(pattern: #"[@$*]\s*(?:P|PHP|₱)?\s*(\d[\d,]*\.\d{2})\s*(?:ea|each|/pc)?"#, options: .caseInsensitive)
    /// "2 Rice", and "1 348 TRAY" (quantity, then a store item code that is
    /// dropped with it).
    private static let leadingQtyRegex = try! NSRegularExpression(pattern: #"^\s*(\d{1,2})\s+(?:\d{3,6}\s+)?(?=\S*[A-Za-z])"#)
    private static let qtyMarkerRegex = try! NSRegularExpression(pattern: #"(?:^|\s)(\d{1,2})\s*[xX@$*]\s*$"#)
    private static let trailingQtyRegex = try! NSRegularExpression(pattern: #"(?:^|\s)(\d{1,2})\s*$"#)
    private static let leadingQtyRowRegex = try! NSRegularExpression(pattern: #"^\s*\d{1,2}\s+\S"#)
}
