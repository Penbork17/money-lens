import SwiftUI

/// One receipt in a list: photo or category icon, store, date and item
/// count, and the amount.
struct ReceiptRow: View {
    let receipt: Receipt
    /// When set (e.g. while filtering by category), the amount shown is this
    /// instead of the receipt total.
    var amountOverride: Decimal? = nil

    private let imageStore = ImageStore()

    var body: some View {
        let category = DashboardStats.mainCategory(of: receipt)
        HStack(spacing: 12) {
            thumbnail(category: category)
            VStack(alignment: .leading, spacing: 2) {
                Text(receipt.merchant.isEmpty ? "Unknown store" : receipt.merchant)
                    .font(Jost.body())
                    .foregroundStyle(Theme.color.ink)
                    .lineLimit(1)
                Text(subtitle(category: category))
                    .font(Jost.caption(size: 13))
                    .foregroundStyle(Theme.color.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Text(Money.format(amountOverride ?? MoneyRules.dashboardTotal(receipt), currencyCode: receipt.currencyCode))
                .font(Jost.headline())
                .foregroundStyle(Theme.color.ink)
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.color.secondary)
        }
        .padding(8)
        .frame(minHeight: 64)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func subtitle(category: Category?) -> String {
        let date = receipt.date.formatted(.dateTime.month(.abbreviated).day())
        let items = receipt.lineItems.count
        // The category is already shown by the row's icon.
        let detail: String? = items > 0 ? "\(items) item\(items == 1 ? "" : "s")" : category?.name
        let parts: [String?] = [date, detail]
        return parts.compactMap { $0 }.joined(separator: " · ")
    }

    @ViewBuilder
    private func thumbnail(category: Category?) -> some View {
        if let filename = receipt.imageFilename, let image = imageStore.load(filename: filename) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .accessibilityHidden(true)
        } else {
            CategoryIcon(category: category, size: 44)
        }
    }
}
