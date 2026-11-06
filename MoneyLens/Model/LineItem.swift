import Foundation
import SwiftData

@Model
final class LineItem {
    var id: UUID
    var name: String
    var quantity: Decimal
    var unitPrice: Decimal
    @Relationship(deleteRule: .nullify) var category: Category?
    var receipt: Receipt?
    /// The name as decoded from the receipt, before any rename. Learned
    /// renames and categories are keyed on it, because that is what the
    /// next receipt from the same store will print.
    var printedName: String?
    /// The app wasn't sure of the category (it fell back to the store's
    /// likely category or to Other). Shown in the "Needs a look" inbox.
    var needsReview: Bool = false
    /// The line exactly as printed ("JnJDwbryBlbryChsCk"), shown under the
    /// name in Review so you can see what the app worked out.
    var receiptText: String?
    /// The name the app chose on its own. A name that differs from it was
    /// changed by you, and is remembered for next time.
    var autoName: String?
    /// The app's name is a best guess at what the receipt meant.
    var nameIsGuess: Bool = false
    /// Other names to offer, one per line (SwiftData stores it as text).
    var nameSuggestionsText: String = ""

    init(
        id: UUID = UUID(),
        name: String,
        quantity: Decimal = 1,
        unitPrice: Decimal,
        category: Category? = nil,
        receipt: Receipt? = nil,
        printedName: String? = nil,
        needsReview: Bool = false,
        receiptText: String? = nil,
        nameIsGuess: Bool = false,
        nameSuggestions: [String] = []
    ) {
        self.id = id
        self.name = name
        self.quantity = quantity
        self.unitPrice = unitPrice
        self.category = category
        self.receipt = receipt
        self.printedName = printedName
        self.needsReview = needsReview
        self.receiptText = receiptText
        self.autoName = printedName == nil ? nil : name
        self.nameIsGuess = nameIsGuess
        self.nameSuggestionsText = nameSuggestions.joined(separator: "\n")
    }

    var lineTotal: Decimal { unitPrice * quantity }

    /// The text learned corrections are keyed on.
    var learningName: String { printedName ?? name }

    var nameSuggestions: [String] {
        get { nameSuggestionsText.split(separator: "\n").map(String.init) }
        set { nameSuggestionsText = newValue.joined(separator: "\n") }
    }

    /// The name reads differently from the printed line: the app decoded it.
    var wasDecoded: Bool {
        guard let receiptText else { return false }
        return ItemKey.normalize(receiptText) != ItemKey.normalize(name)
    }
}
