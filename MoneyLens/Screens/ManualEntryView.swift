import SwiftUI
import SwiftData

struct ManualReceiptDraft {
    struct DraftLine: Identifiable {
        let id = UUID()
        var name: String = ""
        var quantityText: String = "1"
        var unitPriceText: String = ""
    }

    var merchant: String = ""
    var date: Date = .now
    var currencyCode: String = AppSettings.shared.defaultCurrencyCode
    var totalText: String = ""
    var category: Category?
    var lines: [DraftLine] = []

    var total: Decimal? {
        Money.parse(totalText, currency: currencyCode)
    }

    var validationError: String? {
        if merchant.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Enter a merchant"
        }
        guard let total, total > 0 else {
            return "Enter a total amount"
        }
        return nil
    }

    var isValid: Bool { validationError == nil }

    func makeReceipt() -> Receipt {
        makeReceipt(imageFilename: nil)
    }

    func makeReceipt(imageFilename: String?) -> Receipt {
        let items = lines
            .filter { $0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false }
            .map { line in
                LineItem(
                    name: line.name.trimmingCharacters(in: .whitespacesAndNewlines),
                    quantity: Money.parse(line.quantityText, currency: currencyCode) ?? 1,
                    unitPrice: Money.parse(line.unitPriceText, currency: currencyCode) ?? 0
                )
            }
        return Receipt(
            date: date,
            merchant: merchant.trimmingCharacters(in: .whitespacesAndNewlines),
            total: total ?? 0,
            currencyCode: currencyCode,
            // A receipt-level category applies only to non-itemized receipts.
            receiptCategory: items.isEmpty ? category : nil,
            imageFilename: imageFilename,
            lineItems: items
        )
    }
}

struct ManualEntryView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    var isRecovery: Bool = false
    var onRetake: (() -> Void)?
    var attachedImageFilename: String? = nil

    @State private var draft = ManualReceiptDraft()
    @State private var showValidation = false

    var body: some View {
        List {
            if isRecovery {
                Section {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(Theme.color.warning)
                        Text("We couldn't read the total on that one. Retake the photo, or type the receipt in below. The photo stays attached.")
                            .font(Jost.body(size: 15))
                            .foregroundStyle(Theme.color.ink)
                    }
                    .padding(.vertical, 4)
                }
                .listRowBackground(Theme.color.warningFill)
            }

            Section {
                FieldRow(label: "Store") {
                    TextField("Merchant", text: $draft.merchant)
                }
                HStack(spacing: 12) {
                    FieldRow(label: "Total") {
                        TextField("0.00", text: $draft.totalText)
                            .keyboardType(.decimalPad)
                            .accessibilityLabel("Total")
                    }
                    FieldRow(label: "Currency") {
                        TextField("PHP", text: $draft.currencyCode)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.characters)
                    }
                    .frame(width: 110)
                }
                HStack {
                    Text("Date")
                        .font(Jost.body())
                        .foregroundStyle(Theme.color.ink)
                    Spacer()
                    DatePicker("Date", selection: $draft.date, displayedComponents: .date)
                        .labelsHidden()
                        .tint(Theme.color.ink)
                }
                .frame(minHeight: 44)
            }
            .listRowBackground(Theme.color.surface)
            .listRowSeparator(.hidden)

            Section {
                CategoryPicker(selectedCategory: $draft.category)
            } header: {
                header("Category")
            } footer: {
                Text("Used when you don't list items.")
                    .font(Jost.caption(size: 13))
                    .foregroundStyle(Theme.color.secondary)
            }
            .listRowBackground(Theme.color.surface)

            Section {
                ForEach($draft.lines) { $line in
                    VStack(spacing: 8) {
                        TextField("Item name", text: $line.name)
                            .font(Jost.body())
                            .foregroundStyle(Theme.color.ink)
                            .frame(minHeight: 36)
                        HStack(spacing: 8) {
                            smallField("Qty", text: $line.quantityText)
                            Text("×").foregroundStyle(Theme.color.secondary)
                            smallField("Unit price", text: $line.unitPriceText)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .onDelete { draft.lines.remove(atOffsets: $0) }

                Button {
                    draft.lines.append(ManualReceiptDraft.DraftLine())
                } label: {
                    Label("Add an item", systemImage: "plus.circle.fill")
                        .font(Jost.headline(size: 15))
                        .foregroundStyle(Theme.color.ink)
                        .frame(minHeight: 44)
                }
            } header: {
                header("Items (optional)")
            }
            .listRowBackground(Theme.color.surface)

            if showValidation, let error = draft.validationError {
                Section {
                    Text(error)
                        .font(Jost.body(size: 15))
                        .foregroundStyle(Theme.color.danger)
                }
                .listRowBackground(Theme.color.surface)
            }
        }
        .listStyle(.insetGrouped)
        .themedBackground()
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                Button(action: save) {
                    Label("Save receipt", systemImage: "checkmark")
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!draft.isValid)

                if isRecovery, let onRetake {
                    Button {
                        onRetake()
                        dismiss()
                    } label: {
                        Label("Retake photo", systemImage: "camera")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
            }
            .padding(.horizontal, Theme.space(2))
            .padding(.vertical, Theme.space(1))
            .background(Theme.color.background.opacity(0.96))
        }
        .navigationTitle(isRecovery ? "Finish this receipt" : "Add a receipt")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
                    .foregroundStyle(Theme.color.ink)
            }
        }
    }

    private func header(_ text: String) -> some View {
        Text(text)
            .font(Jost.caption())
            .foregroundStyle(Theme.color.secondary)
            .textCase(nil)
    }

    private func smallField(_ label: String, text: Binding<String>) -> some View {
        TextField(label, text: text)
            .font(Jost.body(size: 15))
            .keyboardType(.decimalPad)
            .foregroundStyle(Theme.color.ink)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(Theme.color.surfaceAlt, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .accessibilityLabel(label)
    }

    private func save() {
        guard draft.isValid else {
            showValidation = true
            return
        }
        context.insert(draft.makeReceipt(imageFilename: attachedImageFilename))
        dismiss()
    }
}
