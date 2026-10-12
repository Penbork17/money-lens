import Foundation

protocol ItemClassifier {
    func classify(_ name: String) -> CategoryID?
}
