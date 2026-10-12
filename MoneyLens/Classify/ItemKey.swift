import Foundation

enum ItemKey {
    private static let sizePattern = #"\d+\s*(ml|l|g|kg|pc|pcs|oz)"#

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
