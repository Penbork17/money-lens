import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Override.itemKey) private var overrides: [Override]
    @Query(sort: \Category.order) private var categories: [Category]
    @Query(sort: \Receipt.date) private var receipts: [Receipt]

    @State private var currencyCode = AppSettings.shared.defaultCurrencyCode
    @State private var historyCap = AppSettings.shared.historyCap
    @State private var newCategoryName = ""
    @State private var pendingHistoryCap: Int?

    private let currencies = ["PHP", "USD", "EUR", "GBP", "JPY", "AUD", "CAD", "CNY", "SGD", "HKD"]
    private let capOptions = [0, 20, 50, 100]
    private let imageStore = ImageStore()

    var body: some View {
        List {
            Section {
                Text("Settings")
                    .font(Jost.title(size: 28))
                    .foregroundColor(Theme.color.ink)
            }

            Section("Currency") {
                Picker("Default currency", selection: $currencyCode) {
                    ForEach(currencies, id: \.self) { code in
                        Text(code).tag(code)
                    }
                }
                .pickerStyle(.menu)
                .onChange(of: currencyCode) {
                    AppSettings.shared.defaultCurrencyCode = currencyCode
                }
                Text("Applies to new receipts only.")
                    .font(Jost.body(size: 17))
                    .foregroundColor(Theme.color.secondary)
            }

            Section("Image History") {
                Picker("Keep images", selection: $historyCap) {
                    Text("Forever").tag(0)
                    ForEach(capOptions.filter { $0 > 0 }, id: \.self) { cap in
                        Text("\(cap) most recent").tag(cap)
                    }
                }
                .pickerStyle(.menu)
                .onChange(of: historyCap) { _, newValue in
                    // Shrinking the cap deletes older image files, so confirm first.
                    if newValue > 0, imageCount > newValue {
                        pendingHistoryCap = newValue
                    } else {
                        applyHistoryCap(newValue)
                    }
                }
            }

            Section("Overrides") {
                if overrides.isEmpty {
                    Text("None yet. Categories you change in Review are remembered here and always win over the classifier.")
                        .font(Jost.body(size: 17))
                        .foregroundColor(Theme.color.secondary)
                } else {
                    ForEach(overrides) { override in
                        HStack {
                            Text(override.itemKey)
                                .font(Jost.body(size: 17))
                                .foregroundColor(Theme.color.ink)
                                .lineLimit(1)
                            Spacer()
                            Text(override.category?.name ?? "Other")
                                .font(Jost.body(size: 17))
                                .foregroundColor(Theme.color.ink)
                        }
                        .padding(.vertical, Theme.space(1) / 2)
                    }
                    .onDelete { indexSet in
                        for index in indexSet {
                            context.delete(overrides[index])
                        }
                    }
                }
            }

            Section("Categories") {
                ForEach(categories) { category in
                    @Bindable var category = category
                    HStack {
                        TextField("Name", text: $category.name)
                            .font(Jost.body(size: 17))
                            .foregroundColor(Theme.color.ink)
                        Spacer()
                        Text(category.isBuiltIn ? "Built-in" : "Custom")
                            .font(Jost.body(size: 15))
                            .foregroundColor(Theme.color.secondary)
                    }
                    .padding(.vertical, Theme.space(1) / 2)
                }
                .onDelete { indexSet in
                    for index in indexSet {
                        SettingsStore.deleteCategory(categories[index], into: context)
                    }
                }

                HStack(spacing: Theme.space(1)) {
                    TextField("New category", text: $newCategoryName)
                        .font(Jost.body(size: 17))
                        .frame(height: 44)
                        .padding(.horizontal, Theme.space(1))
                        .background(Theme.color.surface)
                        .cornerRadius(Theme.radius)
                        .submitLabel(.done)

                    Button(action: addCategory) {
                        Text("Add")
                            .font(Jost.body(size: 17))
                            .padding(.horizontal, Theme.space(2))
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .disabled(newCategoryName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(.vertical, Theme.space(1))
            }

            Section("Dataset") {
                ShareLink(
                    item: exportFile,
                    preview: SharePreview("Overrides export")
                ) {
                    Text("Export overrides (CSV)")
                        .font(Jost.body(size: 17))
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
            }
        }
        .background(Theme.color.base)
        .scrollContentBackground(.hidden)
        .confirmationDialog(
            "Delete older receipt images?",
            isPresented: Binding(
                get: { pendingHistoryCap != nil },
                set: { if !$0 { pendingHistoryCap = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete older images", role: .destructive) {
                if let cap = pendingHistoryCap { applyHistoryCap(cap) }
                pendingHistoryCap = nil
            }
            Button("Cancel", role: .cancel) {
                historyCap = AppSettings.shared.historyCap
                pendingHistoryCap = nil
            }
        } message: {
            Text("Only older receipt images are deleted. Receipt data is kept.")
        }
    }

    private var imageCount: Int {
        receipts.filter { $0.imageFilename != nil }.count
    }

    private func applyHistoryCap(_ cap: Int) {
        AppSettings.shared.historyCap = cap
        try? imageStore.rotate(keeping: cap, receipts: receipts)
    }

    private var exportFile: URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("moneylens-overrides.csv")
        try? SettingsStore.exportCSV(overrides: overrides).write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func addCategory() {
        SettingsStore.addCategory(name: newCategoryName, into: context)
        newCategoryName = ""
    }
}