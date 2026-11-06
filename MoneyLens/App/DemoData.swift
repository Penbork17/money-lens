#if DEBUG
import Foundation
import SwiftData

/// Realistic Philippine receipts for screenshots and demos. Debug builds only;
/// loaded when the app is launched with `-demoData` into an empty store.
/// Items are categorized by the real pipeline (store directory, keyword map,
/// bundled model), so the demo shows what the classifier actually does.
enum DemoData {
    static var isRequested: Bool { CommandLine.arguments.contains("-demoData") }

    static func load(into context: ModelContext) {
        guard ((try? context.fetchCount(FetchDescriptor<Receipt>())) ?? 0) == 0 else { return }
        let categories = (try? context.fetch(FetchDescriptor<Category>())) ?? []
        let model = CoreMLItemClassifier.loadFromBundle()
        let calendar = Calendar.current

        for sample in samples {
            let store = MerchantDirectory.find(in: [sample.header])
            let service = ClassifierService(classifier: model ?? FallbackItemClassifier(),
                                            overrides: [], categories: categories, store: store,
                                            merchant: store?.name ?? RegexReceiptParser.merchantName(sample.header))
            let items = sample.items.map { printed, qty, price in
                // Decode like a scan: the demo lines are written as printed.
                let parsed = try? RegexReceiptParser(currencyCode: "PHP").parse(lines: ["STORE", "\(printed) 1.00", "TOTAL 1.00"])
                let decoded = parsed?.lines.first?.name ?? printed
                let resolved = service.resolve(decoded, printed: printed, unitPrice: price)
                return LineItem(name: resolved.displayName ?? decoded, quantity: qty, unitPrice: price,
                                category: resolved.category, printedName: decoded, needsReview: resolved.needsReview,
                                receiptText: printed, nameIsGuess: resolved.nameIsGuess,
                                nameSuggestions: resolved.suggestions)
            }
            let total = items.reduce(Decimal(0)) { $0 + $1.lineTotal }
            let date = calendar.date(byAdding: .day, value: -sample.daysAgo, to: .now) ?? .now
            let receipt = Receipt(date: date, merchant: store?.name ?? RegexReceiptParser.merchantName(sample.header), total: total,
                                  currencyCode: "PHP",
                                  receiptCategory: items.isEmpty ? service.receiptCategory(merchant: sample.header) : nil,
                                  lineItems: items)
            receipt.storeKind = store?.kind.rawValue
            context.insert(receipt)
        }
        try? context.save()
    }

    private struct Sample {
        let header: String
        let daysAgo: Int
        let items: [(String, Decimal, Decimal)]
    }

    private static let samples: [Sample] = [
        Sample(header: "SUPERVALUE INC.", daysAgo: 0, items: [
            ("GAR WhiteBreadRS", 1, 82), ("NissinEggnogReg130", 3, 33.50),
            ("JnJDwbryBlbryChsCk", 1, 85), ("SurfBarKlmnsi350", 2, 23),
            ("BFrshTeryaki450g", 1, 338), ("SFGRD PR WHT 135G", 2, 45.75),
            ("YAKULT Light 5s", 1, 60), ("Sprite Can 320ml", 3, 34.50), ("LadyChoicMyo270mlx3", 1, 89),
        ]),
        Sample(header: "GOLDEN ARCHES DEVELOPMENT CORPORATION", daysAgo: 1, items: [
            ("Chicken Mcdo With Rice", 2, 105), ("Medium Fries", 1, 75), ("Coke Regular", 2, 45),
        ]),
        Sample(header: "PILIPINAS SHELL PETROLEUM", daysAgo: 2, items: [
            ("Shell FuelSave Gasoline", 22.5, 63.40),
        ]),
        Sample(header: "MERCURY DRUG CORPORATION", daysAgo: 3, items: [
            ("Biogesic 500mg Tablet", 10, 5.25), ("Neozep Forte", 10, 7.50), ("Vitamin C Ceelin", 1, 189),
        ]),
        Sample(header: "UNIQLO PHILIPPINES", daysAgo: 4, items: [
            ("Airism Cotton Tee", 2, 590), ("Jeans", 1, 1990),
        ]),
        Sample(header: "NATIONAL BOOK STORE", daysAgo: 6, items: [
            ("Bond Paper Short", 1, 245), ("Panda Ballpen Black", 6, 9.75), ("Spiral Notebook", 3, 48),
        ]),
        Sample(header: "MERALCO", daysAgo: 8, items: [("Electric Bill October", 1, 3480.65)]),
        Sample(header: "JOLLIBEE FOODS CORPORATION", daysAgo: 9, items: [
            ("2pc Chickenjoy", 1, 189), ("Jolly Spaghetti", 1, 70), ("Peach Mango Pie", 2, 45),
        ]),
        Sample(header: "PET EXPRESS", daysAgo: 11, items: [
            ("Pedigree Adult Beef", 1, 615), ("Cat Litter Sand", 1, 299),
        ]),
        Sample(header: "ACE HARDWARE", daysAgo: 13, items: [
            ("Boysen Permacoat White", 1, 845), ("Paint Roller", 1, 189), ("Masking Tape", 2, 55),
        ]),
        Sample(header: "PHILIPPINE SEVEN CORPORATION", daysAgo: 15, items: [
            ("Big Bite Hotdog", 1, 59), ("Kopiko Blanca", 2, 32), ("Globe Load 100", 1, 100),
        ]),
        Sample(header: "ALING NENA'S CARINDERIA", daysAgo: 1, items: [
            ("Adobong Manok W Rice", 1, 95), ("Sinigang Na Baboy", 1, 120),
        ]),
        Sample(header: "MERCURY DRUG CORPORATION", daysAgo: 0, items: [
            ("GleeGrTeaTpste150", 1, 49.75), ("Xtrm Hlds 2s", 1, 38), ("DrWongsSulfrSp135", 1, 72),
        ]),
        Sample(header: "PUREGOLD PRICE CLUB", daysAgo: 35, items: [
            ("Rice Sinandomeng 5kg", 1, 285), ("Century Tuna", 4, 39), ("Lucky Me Pancit Canton", 6, 15),
            ("Downy Garden Bloom", 1, 179), ("Colgate Toothpaste", 1, 125),
        ]),
        Sample(header: "MERALCO", daysAgo: 38, items: [("Electric Bill September", 1, 3120.40)]),
    ]
}
#endif
