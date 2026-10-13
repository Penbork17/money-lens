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
                    Text("We couldn't read this one. Retake, or type it in.")
                        .font(Jost.body(size: 17))
                        .foregroundColor(Theme.color.ink)
                }
            }

            Section {
                Text("Add Receipt")
                    .font(Jost.title(size: 28))
                    .foregroundColor(Theme.color.ink)
            }

            Section("Receipt Info") {
                TextField("Merchant", text: $draft.merchant)
                    .font(Jost.body(size: 17))
                    .frame(height: 44)
                    .padding(.horizontal, Theme.space(1))
                    .background(Theme.color.base)
                    .cornerRadius(Theme.radius)

                DatePicker("Date", selection: $draft.date, displayedComponents: .date)
                    .font(Jost.body(size: 17))
                    .datePickerStyle(.compact)
                    .frame(height: 44)

                TextField("Total", text: $draft.totalText)
                    .font(Jost.body(size: 17))
                    .keyboardType(.decimalPad)
                    .frame(height: 44)
                    .padding(.horizontal, Theme.space(1))
                    .background(Theme.color.base)
                    .cornerRadius(Theme.radius)

                TextField("Currency", text: $draft.currencyCode)
                    .font(Jost.body(size: 17))
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.characters)
                    .frame(height: 44)
                    .padding(.horizontal, Theme.space(1))
                    .background(Theme.color.base)
                    .cornerRadius(Theme.radius)
            }

            Section("Category") {
                CategoryPicker(selectedCategory: $draft.category)
            }

            Section("Line Items") {
                ForEach($draft.lines) { $line in
                    VStack(spacing: Theme.space(1)) {
                        TextField("Item Name", text: $line.name)
                            .font(Jost.body(size: 17))
                            .frame(height: 44)
                            .padding(.horizontal, Theme.space(1))
                            .background(Theme.color.base)
                            .cornerRadius(Theme.radius)

                        HStack(spacing: Theme.space(1)) {
                            TextField("Qty", text: $line.quantityText)
                                .font(Jost.body(size: 17))
                                .keyboardType(.decimalPad)
                                .frame(height: 44)
                                .padding(.horizontal, Theme.space(1))
                                .background(Theme.color.base)
                                .cornerRadius(Theme.radius)

                            TextField("Unit Price", text: $line.unitPriceText)
                                .font(Jost.body(size: 17))
                                .keyboardType(.decimalPad)
                                .frame(height: 44)
                                .padding(.horizontal, Theme.space(1))
                                .background(Theme.color.base)
                                .cornerRadius(Theme.radius)
                        }
                    }
                    .padding(.vertical, Theme.space(1))
                }
                .onDelete { draft.lines.remove(atOffsets: $0) }

                Button {
                    draft.lines.append(ManualReceiptDraft.DraftLine())
                } label: {
                    HStack {
                        Image(systemName: "plus")
                        Text("Add Line Item")
                    }
                    .font(Jost.body(size: 17))
                    .frame(height: 44)
                }
            }

            if showValidation, let error = draft.validationError {
                Section {
                    Text(error)
                        .font(Jost.body(size: 17))
                        .foregroundColor(Theme.color.ink)
                }
            }

            Section {
                Button(action: save) {
                    Text("Save Receipt")
                        .font(Jost.body(size: 17))
                        .foregroundColor(Theme.color.base)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(draft.isValid ? Theme.color.ink : Theme.color.ink.opacity(0.3))
                        .cornerRadius(Theme.radius)
                }
                .disabled(!draft.isValid)

                if isRecovery, let onRetake {
                    Button {
                        onRetake()
                        dismiss()
                    } label: {
                        Text("Retake Photo")
                            .font(Jost.body(size: 17))
                            .foregroundColor(Theme.color.ink)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                    }
                }
            }
        }
        .background(Theme.color.base)
        .scrollContentBackground(.hidden)
        .keyboardSafe()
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
