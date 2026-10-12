import Foundation
import SwiftData

@Model
final class Receipt {
    var id: UUID
    var date: Date
    var merchant: String
    var total: Decimal
    var currencyCode: String
    @Relationship(deleteRule: .nullify) var receiptCategory: Category?
    var imageFilename: String?
    var rawText: String
    @Relationship(deleteRule: .cascade, inverse: \LineItem.receipt) var lineItems: [LineItem]

    init(
        id: UUID = UUID(),
        date: Date = .now,
        merchant: String = "",
        total: Decimal = 0,
        currencyCode: String,
        receiptCategory: Category? = nil,
        imageFilename: String? = nil,
        rawText: String = "",
        lineItems: [LineItem] = []
    ) {
        self.id = id
        self.date = date
        self.merchant = merchant
        self.total = total
        self.currencyCode = currencyCode
        self.receiptCategory = receiptCategory
        self.imageFilename = imageFilename
        self.rawText = rawText
        self.lineItems = lineItems
    }
}
