import Foundation
import SwiftData

enum CategoryID: String, CaseIterable {
    case groceries, produce, dining, essentials, household, hardware
    case electronics, furniture, health, shopping, services, other

    var displayName: String {
        switch self {
        case .electronics: "Electronics & Appliances"
        default: rawValue.capitalized
        }
    }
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
}

enum SeedCategories {
    static func make() -> [Category] {
        CategoryID.allCases.enumerated().map { index, id in
            Category(id: id.rawValue, name: id.displayName, isBuiltIn: true, order: index)
        }
    }
}
