import SwiftUI
import SwiftData

struct DashboardView: View {
    @Query(sort: \Receipt.date, order: .reverse) private var receipts: [Receipt]
    @State private var selectedTimeRange: TimeRange = .month
    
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
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.space(2)) {
                // Header - one bold element
                Text("Dashboard")
                    .font(Jost.title(size: 28))
                    .foregroundColor(Theme.color.ink)
                    .padding(.top, Theme.space(2))
                
                // Time range selector
                Picker("Time Range", selection: $selectedTimeRange) {
                    ForEach(TimeRange.allCases, id: \.self) { range in
                        Text(range.rawValue).tag(range)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, Theme.space(1))
                
                // Bold total
                VStack(alignment: .leading, spacing: Theme.space(1)) {
                    Text("Total Spent")
                        .font(Jost.body(size: 17))
                        .foregroundColor(Theme.color.ink)
                    
                    Text(Money.format(totalSpent, currencyCode: AppSettings.shared.defaultCurrencyCode))
                        .font(Jost.title(size: 34))
                        .foregroundColor(Theme.color.ink)
                }
                .padding(.vertical, Theme.space(2))
                
                // Category breakdown
                if !categoryTotals.isEmpty {
                    VStack(alignment: .leading, spacing: Theme.space(1)) {
                        Text("By Category")
                            .font(Jost.body(size: 17).weight(.semibold))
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
                
                // Receipt image history
                if !filteredReceipts.isEmpty && filteredReceipts.contains(where: { $0.imageFilename != nil }) {
                    VStack(alignment: .leading, spacing: Theme.space(1)) {
                        Text("Receipt Images")
                            .font(Jost.body(size: 17).weight(.semibold))
                            .foregroundColor(Theme.color.ink)
                        
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: Theme.space(1)) {
                                ForEach(filteredReceipts.filter { $0.imageFilename != nil }.prefix(20), id: \.id) { receipt in
                                    if let filename = receipt.imageFilename, let image = imageStore.load(filename: filename) {
                                        Image(uiImage: image)
                                            .resizable()
                                            .scaledToFill()
                                            .frame(width: 80, height: 80)
                                            .clipShape(RoundedRectangle(cornerRadius: Theme.radius))
                                    } else if let filename = receipt.imageFilename {
                                        RoundedRectangle(cornerRadius: Theme.radius)
                                            .fill(Theme.color.base)
                                            .frame(width: 80, height: 80)
                                            .overlay(
                                                Image(systemName: "photo")
                                                    .foregroundColor(Theme.color.ink.opacity(0.5))
                                            )
                                    }
                                }
                            }
                            .padding(.vertical, Theme.space(1) / 2)
                        }
                    }
                    .padding(.vertical, Theme.space(1))
                }
                
                // Recent receipts
                if !recentReceipts.isEmpty {
                    VStack(alignment: .leading, spacing: Theme.space(1)) {
                        Text("Recent Receipts")
                            .font(Jost.body(size: 17).weight(.semibold))
                            .foregroundColor(Theme.color.ink)
                        
                        ForEach(recentReceipts, id: \.id) { receipt in
                            HStack(spacing: Theme.space(1)) {
                                if let filename = receipt.imageFilename, let image = imageStore.load(filename: filename) {
                                    Image(uiImage: image)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 44, height: 44)
                                        .clipShape(RoundedRectangle(cornerRadius: Theme.radius))
                                } else {
                                    RoundedRectangle(cornerRadius: Theme.radius)
                                        .fill(Theme.color.base)
                                        .frame(width: 44, height: 44)
                                        .overlay(
                                            Image(systemName: "doc.text")
                                                .foregroundColor(Theme.color.ink.opacity(0.5))
                                                .font(.system(size: 20))
                                        )
                                }
                                
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(receipt.merchant.isEmpty ? "Unknown" : receipt.merchant)
                                        .font(Jost.body(size: 17))
                                        .foregroundColor(Theme.color.ink)
                                        .lineLimit(1)
                                    Text(receipt.date.formatted(date: .abbreviated, time: .omitted))
                                        .font(Jost.body(size: 15))
                                        .foregroundColor(Theme.color.ink.opacity(0.7))
                                }
                                
                                Spacer()
                                
                                Text(Money.format(MoneyRules.dashboardTotal(receipt), currencyCode: receipt.currencyCode))
                                    .font(Jost.body(size: 17))
                                    .foregroundColor(Theme.color.ink)
                            }
                            .padding(.vertical, Theme.space(1))
                        }
                    }
                    .padding(.vertical, Theme.space(1))
                } else {
                    VStack(alignment: .center, spacing: Theme.space(1)) {
                        Text("No receipts yet")
                            .font(Jost.body(size: 17))
                            .foregroundColor(Theme.color.ink.opacity(0.7))
                        Text("Add manually")
                            .font(Jost.body(size: 17))
                            .foregroundColor(Theme.color.accent)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Theme.space(4))
                }
            }
            .padding(.horizontal, Theme.space(2))
        }
        .background(Theme.color.base)
        .scrollContentBackground(.hidden)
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
