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

    init(
        id: UUID = UUID(),
        name: String,
        quantity: Decimal = 1,
        unitPrice: Decimal,
        category: Category? = nil,
        receipt: Receipt? = nil
    ) {
        self.id = id
        self.name = name
        self.quantity = quantity
        self.unitPrice = unitPrice
        self.category = category
        self.receipt = receipt
    }

    var lineTotal: Decimal { unitPrice * quantity }
}
