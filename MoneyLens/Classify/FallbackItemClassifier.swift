import Foundation

struct FallbackItemClassifier: ItemClassifier {
    func classify(_ name: String) -> CategoryID? {
        return nil
    }
}
