import Foundation
import SwiftData

@Model
final class Override {
    var itemKey: String
    @Relationship(deleteRule: .nullify) var category: Category?

    init(itemKey: String, category: Category? = nil) {
        self.itemKey = itemKey
        self.category = category
    }
}
