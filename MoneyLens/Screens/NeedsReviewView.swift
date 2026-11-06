import SwiftUI
import SwiftData

/// Items the app wasn't sure about. One tap confirms the guess or picks the
/// right category, and the app remembers it for next time.
struct NeedsReviewView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(filter: #Predicate<LineItem> { $0.needsReview == true }) private var items: [LineItem]

    var body: some View {
        List {
            if items.isEmpty {
                Section {
                    VStack(spacing: 12) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 40))
                            .foregroundStyle(Theme.color.success)
                        Text("All sorted")
                            .font(Jost.headline())
                            .foregroundStyle(Theme.color.ink)
                        Text("Nothing needs a look right now.")
                            .font(Jost.body(size: 15))
                            .foregroundStyle(Theme.color.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Theme.space(3))
                }
                .listRowBackground(Theme.color.surface)
            } else {
                Section {
                    ForEach(sortedItems) { item in
                        row(item)
                    }
                } header: {
                    Text("Money Lens guessed these. Pick the right category or tap the check if the guess is fine — it'll remember either way.")
                        .font(Jost.caption(size: 13))
                        .foregroundStyle(Theme.color.secondary)
                        .textCase(nil)
                }
                .listRowBackground(Theme.color.surface)
            }
        }
        .listStyle(.insetGrouped)
        .themedBackground()
        .navigationTitle("Needs a look")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
                    .font(Jost.headline(size: 15))
                    .foregroundStyle(Theme.color.ink)
            }
        }
    }

    private var sortedItems: [LineItem] {
        items.sorted { ($0.receipt?.date ?? .distantPast) > ($1.receipt?.date ?? .distantPast) }
    }

    private func row(_ item: LineItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name.isEmpty ? "Unnamed item" : item.name)
                        .font(Jost.body())
                        .foregroundStyle(Theme.color.ink)
                    Text(detail(item))
                        .font(Jost.caption(size: 13))
                        .foregroundStyle(Theme.color.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Text(Money.format(item.lineTotal, currencyCode: item.receipt?.currencyCode ?? AppSettings.shared.defaultCurrencyCode))
                    .font(Jost.headline())
                    .foregroundStyle(Theme.color.ink)
            }
            HStack {
                CategoryPicker(selectedCategory: Binding(
                    get: { item.category },
                    set: { newValue in
                        guard let newValue else { return }
                        withAnimation { Learning.teachCategory(newValue, for: item, into: context) }
                    }
                ))
                Spacer()
                Button {
                    withAnimation { Learning.confirm(item, into: context) }
                } label: {
                    Label("Looks right", systemImage: "checkmark")
                        .font(Jost.headline(size: 14))
                        .foregroundStyle(Theme.color.onPrimary)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 36)
                        .background(Theme.color.primary, in: Capsule())
                }
                .buttonStyle(.plain)
                .frame(minHeight: 44)
            }
        }
        .padding(.vertical, 4)
    }

    private func detail(_ item: LineItem) -> String {
        var parts: [String] = []
        if let receipt = item.receipt {
            if !receipt.merchant.isEmpty { parts.append(receipt.merchant) }
            parts.append(receipt.date.formatted(.dateTime.month(.abbreviated).day()))
        }
        if item.nameIsGuess { parts.append("name is a best guess") }
        if let printed = item.receiptText ?? item.printedName, printed != item.name { parts.append("printed “\(printed)”") }
        return parts.joined(separator: " · ")
    }
}
