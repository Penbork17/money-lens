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
    @State private var confirmDeleteAll = false

    private let currencies = ["PHP", "USD", "EUR", "GBP", "JPY", "AUD", "CAD", "CNY", "SGD", "HKD"]
    private let capOptions = [0, 20, 50, 100]
    private let imageStore = ImageStore()

    @AppStorage("appearance") private var appearance: AppAppearance = .system
    @Query(sort: \LearnedStore.name) private var learnedStores: [LearnedStore]
    @Query private var budgets: [Budget]
    @Query private var trainingExamples: [TrainingExample]

    var body: some View {
        List {
            Section {
                HStack(spacing: 14) {
                    LensMark()
                        .frame(width: 52, height: 52)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Money Lens")
                            .font(Jost.title(size: 22))
                            .foregroundStyle(Theme.color.ink)
                        Text("Every resibo, sorted. Stays on your phone.")
                            .font(Jost.caption())
                            .foregroundStyle(Theme.color.secondary)
                    }
                }
                .padding(.vertical, 6)
            }
            .listRowBackground(Theme.color.surface)

            Section {
                row("paintpalette", "Appearance") {
                    Picker("Appearance", selection: $appearance) {
                        ForEach(AppAppearance.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                }
                row("pesosign.circle", "Default currency") {
                    Picker("Default currency", selection: $currencyCode) {
                        ForEach(currencies, id: \.self) { code in
                            Text(code).tag(code)
                        }
                    }
                    .labelsHidden()
                    .onChange(of: currencyCode) {
                        AppSettings.shared.defaultCurrencyCode = currencyCode
                    }
                }
                row("photo.stack", "Keep receipt photos") {
                    Picker("Keep images", selection: $historyCap) {
                        Text("Forever").tag(0)
                        ForEach(capOptions.filter { $0 > 0 }, id: \.self) { cap in
                            Text("Latest \(cap)").tag(cap)
                        }
                    }
                    .labelsHidden()
                    .onChange(of: historyCap) { _, newValue in
                        // Shrinking the cap deletes older image files, so confirm first.
                        if newValue > 0, imageCount > newValue {
                            pendingHistoryCap = newValue
                        } else {
                            applyHistoryCap(newValue)
                        }
                    }
                }
            } header: {
                header("Preferences")
            } footer: {
                Text("A new currency applies to new receipts only.")
                    .font(Jost.caption(size: 13))
                    .foregroundStyle(Theme.color.secondary)
            }
            .listRowBackground(Theme.color.surface)
            .tint(Theme.color.ink)

            Section {
                NavigationLink {
                    BudgetsView()
                } label: {
                    row("target", "Monthly budgets") {
                        Text(budgets.isEmpty ? "Not set" : "\(budgets.count) set")
                            .font(Jost.body(size: 15))
                            .foregroundStyle(Theme.color.secondary)
                    }
                }
                ShareLink(item: receiptsExportFile, preview: SharePreview("Money Lens receipts")) {
                    row("tablecells", "Export receipts (CSV)") { EmptyView() }
                }
            } header: {
                header("Money")
            } footer: {
                Text("One row per item, ready for Excel or Google Sheets.")
                    .font(Jost.caption(size: 13))
                    .foregroundStyle(Theme.color.secondary)
            }
            .listRowBackground(Theme.color.surface)

            Section {
                ForEach(categories) { category in
                    @Bindable var category = category
                    HStack(spacing: 12) {
                        CategoryIcon(category: category, size: 34)
                        TextField("Name", text: $category.name)
                            .font(Jost.body())
                            .foregroundStyle(Theme.color.ink)
                        if !category.isBuiltIn {
                            Text("Yours")
                                .font(Jost.caption(size: 13))
                                .foregroundStyle(Theme.color.secondary)
                        }
                    }
                    .frame(minHeight: 44)
                }
                .onDelete { indexSet in
                    for index in indexSet {
                        SettingsStore.deleteCategory(categories[index], into: context)
                    }
                }

                HStack(spacing: 12) {
                    Image(systemName: "plus")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Theme.color.ink)
                        .frame(width: 34, height: 34)
                        .background(Theme.color.surfaceAlt, in: Circle())
                    TextField("New category", text: $newCategoryName)
                        .font(Jost.body())
                        .submitLabel(.done)
                        .onSubmit(addCategory)
                    Button("Add", action: addCategory)
                        .font(Jost.headline(size: 15))
                        .foregroundStyle(Theme.color.ink)
                        .disabled(newCategoryName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .frame(minHeight: 44)
            } header: {
                header("Categories")
            } footer: {
                Text("Rename any category. Deleting one moves its items to Other.")
                    .font(Jost.caption(size: 13))
                    .foregroundStyle(Theme.color.secondary)
            }
            .listRowBackground(Theme.color.surface)

            Section {
                if overrides.isEmpty {
                    Text("Nothing yet. When you fix an item's name or category in Review, Money Lens remembers it here and uses it every time.")
                        .font(Jost.body(size: 15))
                        .foregroundStyle(Theme.color.secondary)
                } else {
                    ForEach(overrides) { override in
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(override.displayName ?? override.itemKey)
                                    .font(Jost.body())
                                    .foregroundStyle(Theme.color.ink)
                                    .lineLimit(1)
                                if override.displayName != nil {
                                    Text("printed “\(override.itemKey)”")
                                        .font(Jost.caption(size: 13))
                                        .foregroundStyle(Theme.color.secondary)
                                        .lineLimit(1)
                                }
                            }
                            Spacer()
                            CategoryChip(category: override.category)
                        }
                        .frame(minHeight: 44)
                    }
                    .onDelete { indexSet in
                        for index in indexSet {
                            context.delete(overrides[index])
                        }
                    }
                }
                ShareLink(item: exportFile, preview: SharePreview("Overrides export")) {
                    Label("Export as CSV", systemImage: "square.and.arrow.up")
                        .font(Jost.headline(size: 15))
                        .foregroundStyle(Theme.color.ink)
                        .frame(minHeight: 44)
                }
            } header: {
                header("Learned from you")
            }
            .listRowBackground(Theme.color.surface)

            if !learnedStores.isEmpty {
                Section {
                    ForEach(learnedStores) { store in
                        HStack(spacing: 12) {
                            Image(systemName: "storefront")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Theme.color.ink)
                                .frame(width: 34, height: 34)
                                .background(Theme.color.surfaceAlt, in: Circle())
                            VStack(alignment: .leading, spacing: 2) {
                                Text(store.name)
                                    .font(Jost.body())
                                    .foregroundStyle(Theme.color.ink)
                                Text(store.kind.title)
                                    .font(Jost.caption(size: 13))
                                    .foregroundStyle(Theme.color.secondary)
                            }
                        }
                        .frame(minHeight: 44)
                    }
                    .onDelete { indexSet in
                        for index in indexSet { context.delete(learnedStores[index]) }
                    }
                } header: {
                    header("Stores you taught")
                }
                .listRowBackground(Theme.color.surface)
            }

            Section {
                Button(role: .destructive) { confirmDeleteAll = true } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "trash")
                            .font(.system(size: 15, weight: .semibold))
                            .frame(width: 34, height: 34)
                            .background(Theme.color.surfaceAlt, in: Circle())
                        Text("Delete all receipts")
                            .font(Jost.body())
                        Spacer()
                    }
                    .frame(minHeight: 44)
                }
                .foregroundStyle(receipts.isEmpty ? Theme.color.secondary : Theme.color.danger)
                .disabled(receipts.isEmpty)
                .accessibilityIdentifier("Delete all receipts")
                .confirmationDialog(
                    "Delete all \(receipts.count) receipt\(receipts.count == 1 ? "" : "s")?",
                    isPresented: $confirmDeleteAll,
                    titleVisibility: .visible
                ) {
                    Button("Delete all receipts", role: .destructive) {
                        SettingsStore.deleteAllReceipts(into: context, imageStore: imageStore)
                    }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("Your receipts, their items and photos are deleted and your totals start from zero. This can't be undone. What Money Lens learned from them stays, so it keeps sorting your items the way you taught it.")
                }
            } header: {
                header("Start over")
            } footer: {
                Text(learningFooter)
                    .font(Jost.caption(size: 13))
                    .foregroundStyle(Theme.color.secondary)
            }
            .listRowBackground(Theme.color.surface)
        }
        .listStyle(.insetGrouped)
        .themedBackground()
        .navigationTitle("Settings")
        // The large title draws blank under the custom bar styling on iOS 26.
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            "Delete older receipt photos?",
            isPresented: Binding(
                get: { pendingHistoryCap != nil },
                set: { if !$0 { pendingHistoryCap = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete older photos", role: .destructive) {
                if let cap = pendingHistoryCap { applyHistoryCap(cap) }
                pendingHistoryCap = nil
            }
            Button("Cancel", role: .cancel) {
                historyCap = AppSettings.shared.historyCap
                pendingHistoryCap = nil
            }
        } message: {
            Text("Only the photos are deleted. Your receipts and totals are kept.")
        }
    }

    private func header(_ text: String) -> some View {
        Text(text)
            .font(Jost.caption())
            .foregroundStyle(Theme.color.secondary)
            .textCase(nil)
    }

    private func row<Control: View>(_ symbol: String, _ title: String, @ViewBuilder control: () -> Control) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.color.ink)
                .frame(width: 34, height: 34)
                .background(Theme.color.surfaceAlt, in: Circle())
            Text(title)
                .font(Jost.body())
                .foregroundStyle(Theme.color.ink)
            Spacer()
            control()
        }
        .frame(minHeight: 44)
    }

    /// What survives a reset, in plain words.
    private var learningFooter: String {
        let learned = trainingExamples.count + PersonalClassifier.examples(from: receipts, overrides: overrides).count
        let fixes = overrides.count
        var kept: [String] = []
        if learned > 0 { kept.append("what it learned from \(learned) item\(learned == 1 ? "" : "s")") }
        if fixes > 0 { kept.append("your \(fixes) fix\(fixes == 1 ? "" : "es")") }
        kept.append("your categories and budgets")
        let list = kept.count == 1 ? kept[0]
            : kept.dropLast().joined(separator: ", ") + " and " + kept.last!
        return "Deletes receipts only. Money Lens keeps \(list)."
    }

    private var imageCount: Int {
        receipts.filter { $0.imageFilename != nil }.count
    }

    private func applyHistoryCap(_ cap: Int) {
        AppSettings.shared.historyCap = cap
        try? imageStore.rotate(keeping: cap, receipts: receipts)
    }

    private var receiptsExportFile: URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("moneylens-receipts.csv")
        try? SettingsStore.exportReceiptsCSV(receipts).write(to: url, atomically: true, encoding: .utf8)
        return url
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