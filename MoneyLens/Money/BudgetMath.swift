import Foundation

/// How spending stands against a monthly budget.
struct BudgetStatus: Equatable {
    enum Level: Equatable { case comfortable, close, over }

    let spent: Decimal
    let limit: Decimal

    /// Money left; negative when over.
    var remaining: Decimal { limit - spent }

    /// Spent as a share of the limit (can exceed 1).
    var fraction: Double {
        guard limit > 0 else { return 0 }
        return NSDecimalNumber(decimal: spent / limit).doubleValue
    }

    /// "Close" from 85% so there's still time to slow down.
    var level: Level {
        if spent > limit { return .over }
        return fraction >= 0.85 ? .close : .comfortable
    }

    static func make(spent: Decimal, limit: Decimal?) -> BudgetStatus? {
        guard let limit, limit > 0 else { return nil }
        return BudgetStatus(spent: spent, limit: limit)
    }
}

enum BudgetMath {
    /// Budget amounts by key (`Budget.overallKey` or a category id).
    static func limits(_ budgets: [Budget]) -> [String: Decimal] {
        Dictionary(budgets.filter { $0.amount > 0 }.map { ($0.key, $0.amount) },
                   uniquingKeysWith: { _, last in last })
    }
}
