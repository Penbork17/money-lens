import Foundation

enum Money {
    static func parse(_ raw: String, currency: String) -> Decimal? {
        let cleaned = raw
            .filter { $0.isNumber || $0 == "." || $0 == "," || $0 == "-" }
            .replacingOccurrences(of: ",", with: "")
        return Decimal(string: cleaned)
    }

    static func format(_ amount: Decimal, currencyCode: String) -> String {
        amount.formatted(
            .currency(code: currencyCode).locale(Locale(identifier: "en_US"))
        )
    }
}
