import Foundation

enum MoneyRules {
    static func lineSum(_ receipt: Receipt) -> Decimal {
        receipt.lineItems.reduce(0) { $0 + $1.lineTotal }
    }

    static func dashboardTotal(_ receipt: Receipt) -> Decimal {
        receipt.total
    }

    static func mismatch(lineSum: Decimal, printedTotal: Decimal, tolerance: Decimal) -> Decimal? {
        let difference = printedTotal - lineSum
        return abs(difference) <= tolerance ? nil : difference
    }
}
