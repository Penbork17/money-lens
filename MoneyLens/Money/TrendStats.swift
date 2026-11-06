import Foundation

/// Month-by-month spending per category, for the Insights chart.
enum TrendStats {
    struct Slice: Identifiable, Equatable {
        let month: Date
        /// Category id, or `TrendStats.otherKey` for the grouped remainder.
        let key: String
        let name: String
        let total: Decimal
        var id: String { "\(month.timeIntervalSince1970)|\(key)" }
    }

    struct Mover: Identifiable {
        let category: Category?
        let current: Decimal
        let previous: Decimal
        var change: Decimal { current - previous }
        var id: String { category?.id ?? "uncategorized" }
    }

    static let otherKey = "__everything_else__"

    /// Start of each of the last `count` calendar months, oldest first.
    static func months(_ count: Int, endingAt now: Date, calendar: Calendar = .current) -> [DateInterval] {
        guard let current = calendar.dateInterval(of: .month, for: now) else { return [] }
        return (0..<count).reversed().compactMap { offset in
            calendar.date(byAdding: .month, value: -offset, to: current.start)
                .flatMap { calendar.dateInterval(of: .month, for: $0) }
        }
    }

    private static func totals(_ receipts: [Receipt], in interval: DateInterval, currency: String) -> [CategoryTotal] {
        let inMonth = receipts.filter { $0.date >= interval.start && $0.date < interval.end }
        return DashboardStats.categoryTotals(inMonth).filter { $0.currency == currency && $0.total > 0 }
    }

    /// The top `top` categories over the window keep their own colour; the
    /// rest are grouped as "Everything else" so the chart stays readable.
    static func monthly(_ receipts: [Receipt], months count: Int = 6, top: Int = 5,
                        currency: String, now: Date = .now, calendar: Calendar = .current) -> [Slice] {
        let windows = months(count, endingAt: now, calendar: calendar)
        let perMonth = windows.map { ($0.start, totals(receipts, in: $0, currency: currency)) }

        var overall: [String: (name: String, total: Decimal)] = [:]
        for (_, entries) in perMonth {
            for entry in entries {
                let key = entry.category?.id ?? otherKey
                overall[key, default: (entry.categoryName, 0)].total += entry.total
            }
        }
        let keep = Set(overall.filter { $0.key != otherKey }
            .sorted { $0.value.total > $1.value.total }
            .prefix(top).map(\.key))

        var slices: [Slice] = []
        for (month, entries) in perMonth {
            var rest: Decimal = 0
            for entry in entries {
                let key = entry.category?.id ?? otherKey
                if keep.contains(key) {
                    slices.append(Slice(month: month, key: key, name: entry.categoryName, total: entry.total))
                } else {
                    rest += entry.total
                }
            }
            if rest > 0 {
                slices.append(Slice(month: month, key: otherKey, name: "Everything else", total: rest))
            }
        }
        return slices
    }

    /// Categories whose spending changed most from last month to this month.
    static func movers(_ receipts: [Receipt], currency: String, limit: Int = 4,
                       now: Date = .now, calendar: Calendar = .current) -> [Mover] {
        let windows = months(2, endingAt: now, calendar: calendar)
        guard windows.count == 2 else { return [] }
        let previous = totals(receipts, in: windows[0], currency: currency)
        let current = totals(receipts, in: windows[1], currency: currency)

        var byKey: [String: (Category?, Decimal, Decimal)] = [:]
        for entry in previous { byKey[entry.category?.id ?? "-", default: (entry.category, 0, 0)].2 += entry.total }
        for entry in current { byKey[entry.category?.id ?? "-", default: (entry.category, 0, 0)].1 += entry.total }
        return byKey.values
            .map { Mover(category: $0.0, current: $0.1, previous: $0.2) }
            .filter { $0.change != 0 }
            .sorted { abs($0.change) > abs($1.change) }
            .prefix(limit)
            .map { $0 }
    }
}
