import Foundation
import SwiftData

/// Something the user taught the app about an item, keyed on the item's
/// normalized printed name: its category, and optionally a better name
/// ("Gleegrtea" → "Glee Green Tea Toothpaste").
@Model
final class Override {
    var itemKey: String
    @Relationship(deleteRule: .nullify) var category: Category?
    var displayName: String?

    init(itemKey: String, category: Category? = nil, displayName: String? = nil) {
        self.itemKey = itemKey
        self.category = category
        self.displayName = displayName
    }
}

/// A store the user identified that the built-in directory doesn't know,
/// e.g. a neighbourhood carinderia or a local hardware shop.
@Model
final class LearnedStore {
    /// `ItemKey.normalize` of the store name as printed.
    var key: String
    var name: String
    /// `Merchant.Kind` raw value.
    var kindRaw: String

    init(key: String, name: String, kind: Merchant.Kind) {
        self.key = key
        self.name = name
        self.kindRaw = kind.rawValue
    }

    var kind: Merchant.Kind { Merchant.Kind(rawValue: kindRaw) ?? .supermarket }

    var merchant: Merchant { Merchant(name: name, kind: kind, aliases: [key]) }
}

/// A monthly spending limit, overall (`key == Budget.overallKey`) or for one
/// category (`key` = category id).
@Model
final class Budget {
    static let overallKey = "overall"

    var key: String
    var amount: Decimal

    init(key: String, amount: Decimal) {
        self.key = key
        self.amount = amount
    }
}
