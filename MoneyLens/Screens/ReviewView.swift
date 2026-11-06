import SwiftUI
import SwiftData

struct ReviewView: View {
    @Environment(\.modelContext) private var context
    @EnvironmentObject private var router: AppRouter
    @Environment(\.dismiss) private var dismiss
    @Bindable var receipt: Receipt
    @State private var showOverrideConfirmation = false
    @State private var overrideMessage = ""
    @Query private var learnedStores: [LearnedStore]

    var body: some View {
        List {
            Section {
                FieldRow(label: "Store") {
                    TextField("Merchant", text: $receipt.merchant)
                        .accessibilityIdentifier("Merchant")
                }
                if !receipt.merchant.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                   !Learning.isKnownStore(receipt, learned: learnedStores) {
                    newStorePrompt
                }
                HStack(spacing: 12) {
                    FieldRow(label: "Total") {
                        TextField("Total", text: Binding(
                            get: { formatDecimal(receipt.total) },
                            set: { receipt.total = Money.parse($0, currency: receipt.currencyCode) ?? receipt.total }
                        ))
                        .keyboardType(.decimalPad)
                        .accessibilityIdentifier("Total")
                    }
                    FieldRow(label: "Currency") {
                        TextField("Currency", text: $receipt.currencyCode)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                    }
                    .frame(width: 110)
                }
                HStack {
                    Text("Date")
                        .font(Jost.body())
                        .foregroundStyle(Theme.color.ink)
                    Spacer()
                    DatePicker("Date", selection: $receipt.date, displayedComponents: .date)
                        .labelsHidden()
                        .tint(Theme.color.ink)
                }
                .frame(minHeight: 44)
            }
            .listRowBackground(Theme.color.surface)
            .listRowSeparator(.hidden)

            if !receipt.lineItems.isEmpty,
               MoneyRules.mismatch(lineSum: lineSum, printedTotal: receipt.total, tolerance: 0.01) != nil {
                Section {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(Theme.color.warning)
                        Text("Items add up to \(formatDecimal(lineSum)), but the receipt says \(formatDecimal(receipt.total)). Check for a missed or misread line.")
                            .font(Jost.body(size: 15))
                            .foregroundStyle(Theme.color.ink)
                    }
                    .padding(.vertical, 4)
                }
                .listRowBackground(Theme.color.warningFill)
            }

            if receipt.lineItems.isEmpty {
                Section {
                    CategoryPicker(selectedCategory: $receipt.receiptCategory)
                        .frame(minHeight: 44)
                } header: {
                    sectionHeader("Category")
                }
                .listRowBackground(Theme.color.surface)
            } else {
                Section {
                    if decodedCount > 0 { decodingSummary }
                    ForEach(receipt.lineItems) { item in
                        LineItemEditor(item: item, onCategoryChanged: { oldCategory, newCategory in
                            handleCategoryChange(item: item, oldCategory: oldCategory, newCategory: newCategory)
                        }, onNameChosen: { name in
                            let confirming = name == item.name
                            Learning.chooseName(name, for: item, into: context)
                            toast(confirming ? "Got it — keeping \(name)" : "Renamed to \(name)")
                        })
                    }
                    .onDelete { indices in
                        for index in indices {
                            context.delete(receipt.lineItems[index])
                        }
                    }
                } header: {
                    sectionHeader("Items", trailing: "\(receipt.lineItems.count) · " + Money.format(lineSum, currencyCode: receipt.currencyCode))
                } footer: {
                    Text("Tap a category to change it, or fix a garbled name. Money Lens remembers both for next time. A question mark means it wasn't sure. Swipe left to remove a line.")
                        .font(Jost.caption(size: 13))
                        .foregroundStyle(Theme.color.secondary)
                }
                .listRowBackground(Theme.color.surface)
            }

            Section {
                Button(action: addLineItem) {
                    Label("Add an item", systemImage: "plus.circle.fill")
                        .font(Jost.headline(size: 15))
                        .foregroundStyle(Theme.color.ink)
                        .frame(minHeight: 44)
                }
            }
            .listRowBackground(Theme.color.surface)
        }
        .listStyle(.insetGrouped)
        .themedBackground()
        .overlay(alignment: .top) {
            if showOverrideConfirmation {
                Label(overrideMessage, systemImage: "checkmark.circle.fill")
                    .font(Jost.headline(size: 15))
                    .foregroundStyle(Theme.color.onHero)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 44)
                    .background(Theme.color.hero, in: Capsule())
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.25), value: showOverrideConfirmation)
        .safeAreaInset(edge: .bottom) {
            Button(action: confirmAndSave) {
                Label("Save receipt", systemImage: "checkmark")
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!canConfirm)
            .padding(.horizontal, Theme.space(2))
            .padding(.vertical, Theme.space(1))
            .background(Theme.color.background.opacity(0.96))
        }
        .navigationTitle("Review")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func sectionHeader(_ text: String, trailing: String? = nil) -> some View {
        HStack {
            Text(text)
            Spacer()
            if let trailing { Text(trailing) }
        }
        .font(Jost.caption())
        .foregroundStyle(Theme.color.secondary)
        .textCase(nil)
    }

    private var canConfirm: Bool {
        !receipt.merchant.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && receipt.total > 0
    }

    private func confirmAndSave() {
        Learning.commitRenames(in: receipt, into: context)
        try? context.save()
        dismiss()
        router.selectedTab = .dashboard
    }

    private var lineSum: Decimal {
        MoneyRules.lineSum(receipt)
    }

    private func formatDecimal(_ value: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 2
        formatter.minimumFractionDigits = 0
        return formatter.string(from: value as NSDecimalNumber) ?? "0"
    }

    private var decodedCount: Int { receipt.lineItems.filter(\.wasDecoded).count }
    private var guessCount: Int { receipt.lineItems.filter(\.nameIsGuess).count }

    /// "Worked out 6 short forms · 1 best guess to check"
    private var decodingSummary: some View {
        HStack(spacing: 10) {
            Image(systemName: "text.magnifyingglass")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.color.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text("Worked out \(decodedCount) of \(receipt.lineItems.count) receipt names")
                    .font(Jost.headline(size: 15))
                    .foregroundStyle(Theme.color.ink)
                Text(guessCount == 0
                     ? "The printed text is under each name."
                     : "\(guessCount) best \(guessCount == 1 ? "guess" : "guesses") to check — tap “Other names” to fix.")
                    .font(Jost.caption(size: 13))
                    .foregroundStyle(Theme.color.secondary)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    private func addLineItem() {
        let newItem = LineItem(name: "", quantity: 1, unitPrice: 0, receipt: receipt)
        context.insert(newItem)
        receipt.lineItems.append(newItem)
    }

    private func handleCategoryChange(item: LineItem, oldCategory: Category?, newCategory: Category?) {
        guard let newCategory,
              !item.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        Learning.teachCategory(newCategory, for: item, into: context)
        toast("Got it — \(item.name) is \(newCategory.name)")
    }

    private func toast(_ message: String) {
        overrideMessage = message
        showOverrideConfirmation = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            showOverrideConfirmation = false
        }
    }

    /// Shown when the store isn't in the directory: one tap teaches it.
    private var newStorePrompt: some View {
        Menu {
            ForEach(Merchant.Kind.pickerOrder, id: \.self) { kind in
                Button(kind.title) {
                    Learning.teachStore(kind: kind, for: receipt, into: context)
                    toast("Saved \(receipt.merchant) as \(kind.title.lowercased())")
                }
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "storefront")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.color.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("New store? Tell us what it is")
                        .font(Jost.headline(size: 15))
                        .foregroundStyle(Theme.color.ink)
                    Text("Future receipts from here get sorted automatically.")
                        .font(Jost.caption(size: 13))
                        .foregroundStyle(Theme.color.secondary)
                }
                Spacer()
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.color.secondary)
            }
            .padding(12)
            .background(Theme.color.warningFill, in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
        }
    }
}

/// Category menu shown as a coloured chip.
struct CategoryPicker: View {
    @Binding var selectedCategory: Category?
    @Query(sort: \Category.order) private var categories: [Category]

    var body: some View {
        Menu {
            ForEach(categories) { category in
                Button {
                    selectedCategory = category
                } label: {
                    Label(category.name, systemImage: category.symbol)
                }
            }
        } label: {
            HStack(spacing: 6) {
                CategoryChip(category: selectedCategory)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.color.secondary)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Category, \(selectedCategory?.name ?? "none")")
    }
}

struct LineItemEditor: View {
    @Bindable var item: LineItem
    var onCategoryChanged: ((Category?, Category?) -> Void)?
    /// A suggested name was picked, or the best guess confirmed (same name).
    var onNameChosen: ((String) -> Void)?
    @State private var previousCategory: Category?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                TextField("Item name", text: $item.name)
                    .font(Jost.body())
                    .foregroundStyle(Theme.color.ink)
                Text(Money.format(item.lineTotal, currencyCode: currency))
                    .font(Jost.headline())
                    .foregroundStyle(Theme.color.ink)
            }
            .onChange(of: item.name) { _, newName in
                // Typing over a best guess settles it.
                if item.nameIsGuess, newName != item.autoName { item.nameIsGuess = false }
            }
            if let printed = item.receiptText, item.wasDecoded || item.nameIsGuess || !item.nameSuggestions.isEmpty {
                printedLine(printed)
            }
            HStack(spacing: 8) {
                CategoryPicker(selectedCategory: $item.category)
                    .onChange(of: item.category) { _, newValue in
                        if previousCategory?.persistentModelID != newValue?.persistentModelID {
                            onCategoryChanged?(previousCategory, newValue)
                            previousCategory = newValue
                        }
                    }
                    .onAppear { previousCategory = item.category }
                if item.needsReview {
                    Image(systemName: "questionmark.circle.fill")
                        .foregroundStyle(Theme.color.warning)
                        .accessibilityLabel("Not sure of this category")
                }
                Spacer(minLength: 4)
                smallField("Qty", value: Binding(
                    get: { formatDecimal(item.quantity) },
                    set: { item.quantity = Money.parse($0, currency: currency) ?? item.quantity }
                ), width: 48)
                Text("×")
                    .font(Jost.body(size: 15))
                    .foregroundStyle(Theme.color.secondary)
                smallField("Unit price", value: Binding(
                    get: { formatDecimal(item.unitPrice) },
                    set: { item.unitPrice = Money.parse($0, currency: currency) ?? item.unitPrice }
                ), width: 76)
            }
        }
        .padding(.vertical, 6)
    }

    private var currency: String {
        item.receipt?.currencyCode ?? AppSettings.shared.defaultCurrencyCode
    }

    /// What the receipt actually printed, a "Best guess" tag, and other names.
    private func printedLine(_ printed: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "receipt")
                .font(.system(size: 11))
                .foregroundStyle(Theme.color.secondary)
            Text(printed)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(Theme.color.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .accessibilityLabel("Printed on the receipt: \(printed)")
            if item.nameIsGuess {
                Text("Best guess")
                    .font(Jost.caption(size: 12))
                    .foregroundStyle(Theme.color.ink)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Theme.color.warningFill, in: Capsule())
            }
            Spacer(minLength: 4)
            if let onNameChosen, item.nameIsGuess || !item.nameSuggestions.isEmpty {
                Menu {
                    if item.nameIsGuess {
                        Button { onNameChosen(item.name) } label: {
                            Label("“\(item.name)” is right", systemImage: "checkmark")
                        }
                    }
                    if !item.nameSuggestions.isEmpty {
                        Section("Did you mean") {
                            ForEach(item.nameSuggestions, id: \.self) { name in
                                Button(name) { onNameChosen(name) }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 3) {
                        Text("Other names")
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .font(Jost.caption(size: 13))
                    .foregroundStyle(Theme.color.ink)
                    .frame(minHeight: 32)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("Other names for \(item.name)")
            }
        }
    }

    private func smallField(_ label: String, value: Binding<String>, width: CGFloat) -> some View {
        TextField(label, text: value)
            .font(Jost.body(size: 15))
            .keyboardType(.decimalPad)
            .multilineTextAlignment(.trailing)
            .foregroundStyle(Theme.color.ink)
            .padding(.horizontal, 8)
            .frame(width: width, height: 36)
            .background(Theme.color.surfaceAlt, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .accessibilityLabel(label)
    }

    private func formatDecimal(_ value: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 2
        formatter.minimumFractionDigits = 0
        return formatter.string(from: value as NSDecimalNumber) ?? "0"
    }
}
