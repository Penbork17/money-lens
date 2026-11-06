import SwiftUI
import SwiftData

/// Monthly budgets: one overall, plus any categories the user wants to watch.
struct BudgetsView: View {
    @Environment(\.modelContext) private var context
    @Query private var budgets: [Budget]
    @Query(sort: \Category.order) private var categories: [Category]

    var body: some View {
        List {
            Section {
                amountRow(key: Budget.overallKey, title: "All spending", icon: AnyView(
                    Image(systemName: "pesosign.circle.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Theme.color.onPrimary)
                        .frame(width: 34, height: 34)
                        .background(Theme.color.primary, in: Circle())
                ))
            } header: {
                header("Monthly total")
            } footer: {
                Text("Home shows how much is left this month and warns you at 85%.")
                    .font(Jost.caption(size: 13))
                    .foregroundStyle(Theme.color.secondary)
            }
            .listRowBackground(Theme.color.surface)

            Section {
                ForEach(categories) { category in
                    amountRow(key: category.id, title: category.name,
                              icon: AnyView(CategoryIcon(category: category, size: 34)))
                }
            } header: {
                header("By category (optional)")
            }
            .listRowBackground(Theme.color.surface)
        }
        .listStyle(.insetGrouped)
        .themedBackground()
        .navigationTitle("Budgets")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
    }

    private func header(_ text: String) -> some View {
        Text(text)
            .font(Jost.caption())
            .foregroundStyle(Theme.color.secondary)
            .textCase(nil)
    }

    private func amountRow(key: String, title: String, icon: AnyView) -> some View {
        HStack(spacing: 12) {
            icon
            Text(title)
                .font(Jost.body())
                .foregroundStyle(Theme.color.ink)
                .lineLimit(1)
            Spacer()
            TextField("No limit", text: binding(for: key))
                .font(Jost.body())
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .foregroundStyle(Theme.color.ink)
                .frame(width: 120)
                .accessibilityLabel("\(title) monthly budget")
        }
        .frame(minHeight: 44)
    }

    private func binding(for key: String) -> Binding<String> {
        Binding(
            get: {
                guard let amount = budgets.first(where: { $0.key == key })?.amount, amount > 0 else { return "" }
                return NSDecimalNumber(decimal: amount).stringValue
            },
            set: { text in
                let amount = Money.parse(text, currency: AppSettings.shared.defaultCurrencyCode) ?? 0
                if let existing = budgets.first(where: { $0.key == key }) {
                    if amount > 0 { existing.amount = amount } else { context.delete(existing) }
                } else if amount > 0 {
                    context.insert(Budget(key: key, amount: amount))
                }
            }
        )
    }
}
