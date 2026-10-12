import Foundation

enum ItemKey {
    private static let sizePattern = #"\d+\s*(?:pcs|pc|kg|ml|oz|l|g)(?![a-z])"#

    static func normalize(_ name: String) -> String {
        let lowered = name.lowercased()
        let withoutSizes = lowered.replacingOccurrences(
            of: sizePattern, with: " ", options: .regularExpression
        )
        let lettersOnly = withoutSizes.replacingOccurrences(
            of: #"[^\p{L}]"#, with: " ", options: .regularExpression
        )
        return lettersOnly.split(separator: " ").joined(separator: " ")
    }
}
