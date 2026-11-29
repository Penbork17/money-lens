import SwiftUI
import SwiftData

/// Every receipt, searchable by store or item, filterable by category and
/// period, with the total of whatever is showing.
struct ReceiptsView: View {
    @Query(sort: \Receipt.date, order: .reverse) private var receipts: [Receipt]
    @Query(sort: \Category.order) private var categories: [Category]
    @State private var search = ReceiptSearch()

    private var results: [Receipt] { search.results(in: receipts) }

    private var selectedCategory: Category? {
        categories.first { $0.id == search.categoryID }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.space(2)) {
                filters
                summary
                if results.isEmpty {
                    emptyState
                } else {
                    Card(padding: 8) {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(results.enumerated()), id: \.element.id) { index, receipt in
                                NavigationLink(value: receipt) {
                                    ReceiptRow(receipt: receipt,
                                               amountOverride: search.categoryID == nil ? nil : search.amount(of: receipt))
                                }
                                .buttonStyle(.plain)
                                if index < results.count - 1 {
                                    Divider().overlay(Theme.color.hairline).padding(.leading, 64)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, Theme.space(2))
            .padding(.bottom, Theme.space(4))
        }
        .themedBackground()
        .navigationTitle("Receipts")
        // The large title draws blank under the custom bar styling on iOS 26.
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search.text, prompt: "Store or item, e.g. 7-Eleven, Milo")
        .navigationDestination(for: Receipt.self) { receipt in
            ReviewView(receipt: receipt)
        }
    }

    private var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Menu {
                    ForEach(SpendingPeriod.allCases) { period in
                        Button {
                            search.period = period
                        } label: {
                            if search.period == period { Label(periodTitle(period), systemImage: "checkmark") }
                            else { Text(periodTitle(period)) }
                        }
                    }
                } label: {
                    chip(periodTitle(search.period), symbol: "calendar", active: search.period != .all)
                }

                Menu {
                    Button("All categories") { search.categoryID = nil }
                    ForEach(categories) { category in
                        Button {
                            search.categoryID = category.id
                        } label: {
                            Label(category.name, systemImage: category.symbol)
                        }
                    }
                } label: {
                    chip(selectedCategory?.name ?? "All categories",
                         symbol: selectedCategory?.symbol ?? "square.grid.2x2",
                         active: selectedCategory != nil)
                }

                if search.categoryID != nil || search.period != .all || !search.text.isEmpty {
                    Button("Clear") { search = ReceiptSearch() }
                        .font(Jost.headline(size: 14))
                        .foregroundStyle(Theme.color.ink)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                }
            }
        }
    }

    private func periodTitle(_ period: SpendingPeriod) -> String {
        switch period {
        case .week: "This week"
        case .month: "This month"
        case .year: "This year"
        case .all: "Any time"
        }
    }

    private func chip(_ title: String, symbol: String, active: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).font(.system(size: 13, weight: .semibold))
            Text(title).font(Jost.headline(size: 14)).lineLimit(1)
            Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold))
        }
        .foregroundStyle(active ? Theme.color.onPrimary : Theme.color.ink)
        .padding(.horizontal, 14)
        .frame(minHeight: 40)
        .background(active ? Theme.color.primary : Theme.color.surface, in: Capsule())
        .frame(minHeight: 44)
    }

    private var summary: some View {
        let totals = search.totals(of: results)
        return HStack(alignment: .firstTextBaseline) {
            Text("\(results.count) receipt\(results.count == 1 ? "" : "s")")
                .font(Jost.body(size: 15))
                .foregroundStyle(Theme.color.secondary)
            Spacer()
            Text(totals.map { Money.format($0.total, currencyCode: $0.currency) }.joined(separator: " + "))
                .font(Jost.title(size: 22))
                .foregroundStyle(Theme.color.ink)
        }
        .padding(.horizontal, 4)
        .accessibilityElement(children: .combine)
    }

    private var emptyState: some View {
        Card(padding: Theme.space(3)) {
            VStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 30))
                    .foregroundStyle(Theme.color.secondary)
                Text(receipts.isEmpty ? "No receipts yet" : "Nothing matches")
                    .font(Jost.headline())
                    .foregroundStyle(Theme.color.ink)
                Text(receipts.isEmpty ? "Scanned receipts will show up here." : "Try another word or clear the filters.")
                    .font(Jost.body(size: 15))
                    .foregroundStyle(Theme.color.secondary)
            }
            .frame(maxWidth: .infinity)
        }
    }
}
