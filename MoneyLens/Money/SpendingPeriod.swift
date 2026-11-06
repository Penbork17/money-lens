import Foundation

/// Calendar-aligned spending periods for the dashboard: "this month" means
/// the 1st to today, not the last 30 days, so the number matches how people
/// budget. Each period can name the one before it for comparison.
enum SpendingPeriod: String, CaseIterable, Identifiable {
    case week, month, year, all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .week: "Week"
        case .month: "Month"
        case .year: "Year"
        case .all: "All"
        }
    }

    /// "this month", used in sentences.
    var phrase: String {
        switch self {
        case .week: "this week"
        case .month: "this month"
        case .year: "this year"
        case .all: "all time"
        }
    }

    private var component: Calendar.Component? {
        switch self {
        case .week: .weekOfYear
        case .month: .month
        case .year: .year
        case .all: nil
        }
    }

    /// The period containing `date`, or nil for all time.
    func interval(containing date: Date, calendar: Calendar = .current) -> DateInterval? {
        guard let component else { return nil }
        return calendar.dateInterval(of: component, for: date)
    }

    /// The period immediately before the one containing `date`.
    func previousInterval(before date: Date, calendar: Calendar = .current) -> DateInterval? {
        guard let component, let current = interval(containing: date, calendar: calendar),
              let earlier = calendar.date(byAdding: component, value: -1, to: current.start) else { return nil }
        return calendar.dateInterval(of: component, for: earlier)
    }

    func receipts(_ receipts: [Receipt], in interval: DateInterval?) -> [Receipt] {
        guard let interval else { return receipts }
        return receipts.filter { $0.date >= interval.start && $0.date < interval.end }
    }
}

/// How this period compares with the previous one, in one currency.
struct PeriodComparison: Equatable {
    let current: Decimal
    let previous: Decimal

    /// Signed change as a fraction of the previous total; nil when there is
    /// nothing to compare against.
    var change: Double? {
        guard previous > 0 else { return nil }
        let diff = NSDecimalNumber(decimal: current - previous).doubleValue
        return diff / NSDecimalNumber(decimal: previous).doubleValue
    }

    static func make(_ receipts: [Receipt], period: SpendingPeriod, currency: String,
                     now: Date = .now, calendar: Calendar = .current) -> PeriodComparison? {
        guard let previousInterval = period.previousInterval(before: now, calendar: calendar) else { return nil }
        func total(_ list: [Receipt]) -> Decimal {
            list.filter { $0.currencyCode == currency }.reduce(0) { $0 + MoneyRules.dashboardTotal($1) }
        }
        let current = period.receipts(receipts, in: period.interval(containing: now, calendar: calendar))
        let previous = period.receipts(receipts, in: previousInterval)
        return PeriodComparison(current: total(current), previous: total(previous))
    }
}
