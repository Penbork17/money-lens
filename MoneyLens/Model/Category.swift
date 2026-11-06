import Foundation
import SwiftData

/// Built-in spending categories, shaped around where Filipino households
/// actually spend: supermarkets and palengke, fast food, sari-sari and
/// convenience stores, pharmacies, malls, fuel and fares, bills and load.
///
/// Raw values are persisted (`Category.id`), so existing ids never change
/// meaning: `shopping` is now clothing & fashion only, and the toys, school
/// supplies, pet items, fares and bills it and `services` used to absorb have
/// their own categories.
enum CategoryID: String, CaseIterable {
    case groceries, produce, dining, essentials, household, hardware
    case electronics, furniture, health, shopping, services, other
    case transport, bills, school, pets, leisure

    var displayName: String {
        switch self {
        case .groceries: "Groceries"
        case .produce: "Fresh Market"
        case .dining: "Dining"
        case .essentials: "Personal Care"
        case .household: "Household"
        case .hardware: "Hardware"
        case .electronics: "Electronics & Appliances"
        case .furniture: "Home & Furniture"
        case .health: "Health & Pharmacy"
        case .shopping: "Clothing & Fashion"
        case .services: "Services"
        case .other: "Other"
        case .transport: "Transport & Fuel"
        case .bills: "Bills & Load"
        case .school: "School & Office"
        case .pets: "Pets"
        case .leisure: "Leisure & Hobbies"
        }
    }

    /// Display names this category shipped with before, so a rename only
    /// touches categories the user has not renamed themselves.
    var legacyDisplayNames: [String] {
        switch self {
        case .produce: ["Produce"]
        case .essentials: ["Essentials"]
        case .furniture: ["Furniture"]
        case .health: ["Health"]
        case .shopping: ["Shopping"]
        default: []
        }
    }

    /// SF Symbol shown beside the category.
    var symbol: String {
        switch self {
        case .groceries: "cart"
        case .produce: "carrot"
        case .dining: "fork.knife"
        case .essentials: "drop"
        case .household: "house"
        case .hardware: "hammer"
        case .electronics: "bolt"
        case .furniture: "sofa"
        case .health: "cross.case"
        case .shopping: "tshirt"
        case .services: "scissors"
        case .other: "square.grid.2x2"
        case .transport: "fuelpump"
        case .bills: "doc.text"
        case .school: "pencil.and.ruler"
        case .pets: "pawprint"
        case .leisure: "gamecontroller"
        }
    }

    /// Order shown in pickers and the dashboard legend.
    static let displayOrder: [CategoryID] = [
        .groceries, .produce, .dining, .transport, .bills, .health,
        .essentials, .household, .shopping, .electronics, .hardware,
        .furniture, .school, .pets, .leisure, .services, .other,
    ]
}

@Model
final class Category {
    var id: String
    var name: String
    var isBuiltIn: Bool
    var order: Int
    @Relationship(deleteRule: .nullify, inverse: \Receipt.receiptCategory) var receipts: [Receipt]
    @Relationship(deleteRule: .nullify, inverse: \LineItem.category) var lineItems: [LineItem]
    @Relationship(deleteRule: .nullify, inverse: \Override.category) var overrides: [Override]

    init(id: String, name: String, isBuiltIn: Bool = false, order: Int = 0) {
        self.id = id
        self.name = name
        self.isBuiltIn = isBuiltIn
        self.order = order
        self.receipts = []
        self.lineItems = []
        self.overrides = []
    }

    var builtInID: CategoryID? { CategoryID(rawValue: id) }

    /// Symbol for built-ins; a neutral tag for user-created categories.
    var symbol: String { builtInID?.symbol ?? "tag" }
}

enum SeedCategories {
    static func make() -> [Category] {
        CategoryID.displayOrder.enumerated().map { index, id in
            Category(id: id.rawValue, name: id.displayName, isBuiltIn: true, order: index)
        }
    }

    /// Brings an existing store up to the current built-in set: inserts any
    /// built-in that is missing (installs from before a category was added),
    /// applies renames the user has not overridden, and re-sorts built-ins
    /// into `displayOrder` with user categories after them. Receipts, items
    /// and overrides are never touched. Idempotent.
    static func sync(_ existing: [Category], insert: (Category) -> Void) {
        let byID = Dictionary(existing.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for (index, id) in CategoryID.displayOrder.enumerated() {
            if let category = byID[id.rawValue] {
                if id.legacyDisplayNames.contains(category.name) { category.name = id.displayName }
                category.order = index
            } else {
                insert(Category(id: id.rawValue, name: id.displayName, isBuiltIn: true, order: index))
            }
        }
        let custom = existing.filter { !$0.isBuiltIn }.sorted { $0.order < $1.order }
        for (offset, category) in custom.enumerated() {
            category.order = CategoryID.displayOrder.count + offset
        }
    }
}
