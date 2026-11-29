import SwiftUI
import SwiftData
import Charts

/// Spending over the last six months, and what changed most this month.
struct InsightsView: View {
    @Query(sort: \Receipt.date) private var receipts: [Receipt]
    @Query(sort: \Category.order) private var categories: [Category]

    private var currency: String { AppSettings.shared.defaultCurrencyCode }
    private var slices: [TrendStats.Slice] { TrendStats.monthly(receipts, currency: currency) }
    private var movers: [TrendStats.Mover] { TrendStats.movers(receipts, currency: currency) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.space(3)) {
                if slices.isEmpty {
                    Card(padding: Theme.space(3)) {
                        VStack(spacing: 8) {
                            Image(systemName: "chart.bar.xaxis")
                                .font(.system(size: 32))
                                .foregroundStyle(Theme.color.secondary)
                            Text("Trends appear after your first receipts")
                                .font(Jost.headline())
                                .foregroundStyle(Theme.color.ink)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                    }
                } else {
                    chartCard
                    if !movers.isEmpty { moversCard }
                }
            }
            .padding(.horizontal, Theme.space(2))
            .padding(.bottom, Theme.space(4))
        }
        .themedBackground()
        .navigationTitle("Insights")
        // The large title draws blank under the custom bar styling on iOS 26.
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Always the full six months, so quiet months show as gaps.
    private var chartDomain: ClosedRange<Date> {
        let months = TrendStats.months(6, endingAt: .now)
        guard let first = months.first?.start, let last = months.last?.end else { return Date.now...Date.now }
        return first...last
    }

    private var keysInOrder: [String] {
        var seen: [String] = []
        for slice in slices where !seen.contains(slice.key) { seen.append(slice.key) }
        return seen.sorted { lhs, rhs in
            if lhs == TrendStats.otherKey { return false }
            if rhs == TrendStats.otherKey { return true }
            return total(for: lhs) > total(for: rhs)
        }
    }

    private func total(for key: String) -> Decimal {
        slices.filter { $0.key == key }.reduce(0) { $0 + $1.total }
    }

    private func color(for key: String) -> Color {
        key == TrendStats.otherKey
            ? Theme.color.secondary.opacity(0.45)
            : Theme.categoryColor(categories.first { $0.id == key })
    }

    private func name(for key: String) -> String {
        slices.first { $0.key == key }?.name ?? ""
    }

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: Theme.space(1)) {
            SectionTitle(text: "Last 6 months", trailing: currency)
            Card {
                VStack(alignment: .leading, spacing: Theme.space(2)) {
                    Chart(slices) { slice in
                        BarMark(
                            x: .value("Month", slice.month, unit: .month),
                            y: .value("Spent", NSDecimalNumber(decimal: slice.total).doubleValue)
                        )
                        .foregroundStyle(by: .value("Category", slice.name))
                        .cornerRadius(4)
                    }
                    .chartForegroundStyleScale(domain: keysInOrder.map(name(for:)),
                                               range: keysInOrder.map(color(for:)))
                    .chartLegend(.hidden)
                    .chartXScale(domain: chartDomain)
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .month)) { _ in
                            AxisValueLabel(format: .dateTime.month(.abbreviated))
                                .font(Jost.caption(size: 12))
                        }
                    }
                    .chartYAxis {
                        AxisMarks(position: .leading) { value in
                            AxisGridLine().foregroundStyle(Theme.color.hairline)
                            AxisValueLabel {
                                if let amount = value.as(Double.self) {
                                    Text(amount >= 1000 ? "\(Int(amount / 1000))k" : "\(Int(amount))")
                                        .font(Jost.caption(size: 12))
                                }
                            }
                        }
                    }
                    .frame(height: 220)
                    .accessibilityLabel("Monthly spending by category for the last six months")

                    LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)],
                              alignment: .leading, spacing: 8) {
                        ForEach(keysInOrder, id: \.self) { key in
                            HStack(spacing: 6) {
                                Circle().fill(color(for: key)).frame(width: 10, height: 10)
                                Text(name(for: key))
                                    .font(Jost.caption(size: 13))
                                    .foregroundStyle(Theme.color.ink)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
            }
        }
    }

    private var moversCard: some View {
        VStack(alignment: .leading, spacing: Theme.space(1)) {
            SectionTitle(text: "Biggest changes", trailing: "vs last month")
            Card {
                VStack(spacing: 14) {
                    ForEach(movers) { mover in
                        HStack(spacing: 12) {
                            CategoryIcon(category: mover.category, size: 36)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(mover.category?.name ?? "Uncategorized")
                                    .font(Jost.body())
                                    .foregroundStyle(Theme.color.ink)
                                Text("\(Money.format(mover.previous, currencyCode: currency)) → \(Money.format(mover.current, currencyCode: currency))")
                                    .font(Jost.caption(size: 13))
                                    .foregroundStyle(Theme.color.secondary)
                            }
                            Spacer()
                            let up = mover.change > 0
                            Label((up ? "+" : "−") + Money.format(abs(mover.change), currencyCode: currency),
                                  systemImage: up ? "arrow.up.right" : "arrow.down.right")
                                .font(Jost.headline(size: 15))
                                .foregroundStyle(up ? Theme.color.danger : Theme.color.success)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }
}
