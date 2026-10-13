import SwiftUI
import SwiftData

struct DashboardView: View {
    @Query(sort: \Receipt.date, order: .reverse) private var receipts: [Receipt]
    @State private var selectedTimeRange: TimeRange = .month
    @State private var showManualEntry = false
    var onScan: () -> Void = {}

    private let imageStore = ImageStore()

    enum TimeRange: String, CaseIterable {
        case week = "Week"
        case month = "Month"
        case all = "All"
    }

    private var filteredReceipts: [Receipt] {
        switch selectedTimeRange {
        case .week:
            let calendar = Calendar.current
            let start = calendar.date(byAdding: .weekOfYear, value: -1, to: .now) ?? .now
            return receipts.filter { $0.date >= start }
        case .month:
            let calendar = Calendar.current
            let start = calendar.date(byAdding: .month, value: -1, to: .now) ?? .now
            return receipts.filter { $0.date >= start }
        case .all:
            return receipts
        }
    }

    private var totalSpent: Decimal {
        filteredReceipts.reduce(0) { $0 + MoneyRules.dashboardTotal($1) }
    }

    private var categoryTotals: [CategoryTotal] {
        let grouped = Dictionary(grouping: filteredReceipts) { $0.receiptCategory }
        return grouped.compactMap { category, receipts in
            let total = receipts.reduce(0) { $0 + MoneyRules.dashboardTotal($1) }
            if total == 0 && category == nil { return nil }
            return CategoryTotal(
                category: category,
                total: total,
                count: receipts.count
            )
        }
        .sorted { $0.total > $1.total }
    }

    private var recentReceipts: [Receipt] {
        Array(filteredReceipts.prefix(10))
    }

    private var imageReceipts: [Receipt] {
        Array(filteredReceipts.filter { $0.imageFilename != nil }.prefix(9))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.space(2)) {
                // Header is regular; the total below is the view's one bold element.
                Text("Dashboard")
                    .font(Jost.body(size: 28))
                    .foregroundColor(Theme.color.ink)
                    .padding(.top, Theme.space(2))

                Picker("Time Range", selection: $selectedTimeRange) {
                    ForEach(TimeRange.allCases, id: \.self) { range in
                        Text(range.rawValue).tag(range)
                    }
                }
                .pickerStyle(.segmented)
                .frame(minHeight: 44)
                .padding(.horizontal, Theme.space(1))

                VStack(alignment: .leading, spacing: Theme.space(1)) {
                    Text("Total Spent")
                        .font(Jost.body(size: 17))
                        .foregroundColor(Theme.color.ink)

                    Text(Money.format(totalSpent, currencyCode: AppSettings.shared.defaultCurrencyCode))
                        .font(Jost.title(size: 34))
                        .foregroundColor(Theme.color.ink)
                        .accessibilityLabel("Total spent " + Money.format(totalSpent, currencyCode: AppSettings.shared.defaultCurrencyCode))

                    if !receipts.isEmpty {
                        Button("Add manually", action: { showManualEntry = true })
                            .font(Jost.body(size: 17))
                            .foregroundColor(Theme.color.ink)
                            .frame(minHeight: 44)
                    }
                }
                .padding(.vertical, Theme.space(2))

                if !categoryTotals.isEmpty {
                    VStack(alignment: .leading, spacing: Theme.space(1)) {
                        Text("By Category")
                            .font(Jost.body(size: 17).weight(.medium))
                            .foregroundColor(Theme.color.ink)

                        ForEach(categoryTotals, id: \.id) { item in
                            HStack {
                                Text(item.categoryName)
                                    .font(Jost.body(size: 17))
                                    .foregroundColor(Theme.color.ink)
                                    .lineLimit(1)
                                Spacer()
                                Text(Money.format(item.total, currencyCode: AppSettings.shared.defaultCurrencyCode))
                                    .font(Jost.body(size: 17))
                                    .foregroundColor(Theme.color.ink)
                            }
                            .padding(.vertical, Theme.space(1) / 2)
                        }
                    }
                    .padding(.vertical, Theme.space(1))
                }

                if !imageReceipts.isEmpty {
                    VStack(alignment: .leading, spacing: Theme.space(1)) {
                        Text("Receipt Images")
                            .font(Jost.body(size: 17).weight(.medium))
                            .foregroundColor(Theme.color.ink)

                        LazyVGrid(
                            columns: [GridItem(.flexible(), spacing: Theme.space(1)),
                                      GridItem(.flexible(), spacing: Theme.space(1)),
                                      GridItem(.flexible(), spacing: Theme.space(1))],
                            spacing: Theme.space(1)
                        ) {
                            ForEach(imageReceipts, id: \.id) { receipt in
                                NavigationLink(value: receipt) {
                                    receiptThumbnail(for: receipt)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, Theme.space(1) / 2)
                    }
                    .padding(.vertical, Theme.space(1))
                }

                if !recentReceipts.isEmpty {
                    VStack(alignment: .leading, spacing: Theme.space(1)) {
                        Text("Recent Receipts")
                            .font(Jost.body(size: 17).weight(.medium))
                            .foregroundColor(Theme.color.ink)

                        ForEach(recentReceipts, id: \.id) { receipt in
                            NavigationLink(value: receipt) {
                                HStack(spacing: Theme.space(1)) {
                                    receiptThumbnail(for: receipt, size: 44)
                                        .accessibilityHidden(true)

                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(receipt.merchant.isEmpty ? "Unknown" : receipt.merchant)
                                            .font(Jost.body(size: 17))
                                            .foregroundColor(Theme.color.ink)
                                            .lineLimit(1)
                                        Text(receipt.date.formatted(date: .abbreviated, time: .omitted))
                                            .font(Jost.body(size: 15))
                                            .foregroundColor(Theme.color.secondary)
                                    }

                                    Spacer()

                                    Text(Money.format(MoneyRules.dashboardTotal(receipt), currencyCode: receipt.currencyCode))
                                        .font(Jost.body(size: 17))
                                        .foregroundColor(Theme.color.ink)
                                }
                                .padding(.vertical, Theme.space(1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, Theme.space(1))
                } else {
                    VStack(alignment: .center, spacing: Theme.space(1)) {
                        Text("No receipts yet")
                            .font(Jost.body(size: 17))
                            .foregroundColor(Theme.color.secondary)
                        Button("Scan a receipt", action: onScan)
                            .font(Jost.body(size: 17))
                            .foregroundColor(Theme.color.ink)
                            .frame(minHeight: 44)
                        Button("Add manually", action: { showManualEntry = true })
                            .font(Jost.body(size: 17))
                            .foregroundColor(Theme.color.ink)
                            .frame(minHeight: 44)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Theme.space(4))
                }
            }
            .padding(.horizontal, Theme.space(2))
        }
        .background(Theme.color.base)
        .scrollContentBackground(.hidden)
        .sheet(isPresented: $showManualEntry) {
            ManualEntryView()
        }
    }

    @ViewBuilder
    private func receiptThumbnail(for receipt: Receipt, size: CGFloat = 96) -> some View {
        if let filename = receipt.imageFilename, let image = imageStore.load(filename: filename) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: Theme.radius))
        } else {
            RoundedRectangle(cornerRadius: Theme.radius)
                .fill(Theme.color.secondary.opacity(0.12))
                .frame(width: size, height: size)
                .overlay(
                    Image(systemName: "doc.text")
                        .font(.system(size: size * 0.45))
                        .foregroundColor(Theme.color.secondary)
                )
                .accessibilityHidden(true)
        }
    }
}

struct CategoryTotal: Identifiable {
    let id = UUID()
    let category: Category?
    let total: Decimal
    let count: Int

    var categoryName: String {
        category?.name ?? "Uncategorized"
    }
}