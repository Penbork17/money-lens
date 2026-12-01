import Foundation
import SwiftData

/// One thing the personal model learned from a saved item, kept apart from
/// the receipt so that deleting receipts doesn't undo the learning.
/// Written when receipts are cleared (`SettingsStore.deleteAllReceipts`);
/// while a receipt exists, the model learns from it directly.
@Model
final class TrainingExample {
    /// The item's printed and decoded words.
    var text: String
    /// `ItemKey.normalize` of the printed name, so a later correction of the
    /// same item relabels this example too.
    var itemKey: String
    var storeKind: String?
    var storeKey: String?
    /// `Category.id`.
    var categoryID: String
    /// You corrected or renamed it (weighs more than a saved guess).
    var corrected: Bool

    init(text: String, itemKey: String, storeKind: String?, storeKey: String?, categoryID: String, corrected: Bool) {
        self.text = text
        self.itemKey = itemKey
        self.storeKind = storeKind
        self.storeKey = storeKey
        self.categoryID = categoryID
        self.corrected = corrected
    }
}
