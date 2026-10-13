import SwiftUI
import SwiftData

struct ReviewView: View {
    @Environment(\.modelContext) private var context
    @Bindable var receipt: Receipt
    @State private var showOverrideConfirmation = false
    @State private var overrideMessage = ""
    
    var body: some View {
        List {
            Section("Receipt Info") {
                VStack(spacing: Theme.space(1)) {
                    HStack {
                        Text("Merchant")
                            .font(Jost.body(size: 17))
                        Spacer()
                    }
                    TextField("Merchant", text: $receipt.merchant)
                        .font(Jost.body(size: 17))
                        .frame(height: 44)
                        .padding(.horizontal, Theme.space(1))
                        .background(Theme.color.base)
                        .cornerRadius(Theme.radius)
                }
                .padding(.vertical, Theme.space(1))
                
                VStack(spacing: Theme.space(1)) {
                    HStack {
                        Text("Date")
                            .font(Jost.body(size: 17))
                        Spacer()
                    }
                    DatePicker("", selection: $receipt.date, displayedComponents: .date)
                        .datePickerStyle(.compact)
                        .frame(height: 44)
                }
                .padding(.vertical, Theme.space(1))
                
                VStack(spacing: Theme.space(1)) {
                    HStack {
                        Text("Total")
                            .font(Jost.body(size: 17))
                        Spacer()
                    }
                    TextField("Total", text: Binding(
                        get: { formatDecimal(receipt.total) },
                        set: { receipt.total = Money.parse($0, currency: receipt.currencyCode) ?? receipt.total }
                    ))
                    .font(Jost.body(size: 17))
                    .keyboardType(.decimalPad)
                    .frame(height: 44)
                    .padding(.horizontal, Theme.space(1))
                    .background(Theme.color.base)
                    .cornerRadius(Theme.radius)
                }
                .padding(.vertical, Theme.space(1))
                
                VStack(spacing: Theme.space(1)) {
                    HStack {
                        Text("Currency")
                            .font(Jost.body(size: 17))
                        Spacer()
                    }
                    TextField("Currency", text: $receipt.currencyCode)
                        .font(Jost.body(size: 17))
                        .frame(height: 44)
                        .padding(.horizontal, Theme.space(1))
                        .background(Theme.color.base)
                        .cornerRadius(Theme.radius)
                }
                .padding(.vertical, Theme.space(1))
            }
            
            if receipt.lineItems.isEmpty {
                Section("Category") {
                    VStack(spacing: Theme.space(1)) {
                        HStack {
                            Text("Receipt Category")
                                .font(Jost.body(size: 17))
                            Spacer()
                        }
                        CategoryPicker(selectedCategory: $receipt.receiptCategory)
                    }
                    .padding(.vertical, Theme.space(1))
                }
            } else {
                Section("Line Items") {
                    ForEach(receipt.lineItems) { item in
                        LineItemEditor(
                            item: item,
                            onCategoryChanged: { oldCategory, newCategory in
                                handleCategoryChange(item: item, oldCategory: oldCategory, newCategory: newCategory)
                            }
                        )
                    }
                    .onDelete { indices in
                        for index in indices {
                            context.delete(receipt.lineItems[index])
                        }
                    }
                    
                    Button(action: addLineItem) {
                        HStack {
                            Image(systemName: "plus")
                            Text("Add Line Item")
                        }
                        .font(Jost.body(size: 17))
                        .frame(height: 44)
                    }
                }
            }
            
            if let mismatch = MoneyRules.mismatch(lineSum: lineSum, printedTotal: receipt.total, tolerance: 0.01) {
                Section {
                    Text("Lines add to \(formatDecimal(lineSum)), receipt says \(formatDecimal(receipt.total)) — fix?")
                        .font(Jost.body(size: 17))
                        .foregroundColor(Theme.color.ink)
                }
            }
            
            if showOverrideConfirmation {
                Section {
                    Text(overrideMessage)
                        .font(Jost.body(size: 17))
                        .foregroundColor(Theme.color.ink)
                }
            }
        }
        .background(Theme.color.base)
        .scrollContentBackground(.hidden)
        .keyboardSafe()
        .navigationTitle("Review")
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
    
    private func addLineItem() {
        let newItem = LineItem(name: "", quantity: 1, unitPrice: 0, receipt: receipt)
        context.insert(newItem)
        receipt.lineItems.append(newItem)
    }
    
    private func handleCategoryChange(item: LineItem, oldCategory: Category?, newCategory: Category?) {
        let classifier = ClassifierService(
            classifier: CoreMLItemClassifier.loadFromBundle() ?? FallbackItemClassifier(),
            overrides: []
        )
        let classified = classifier.category(for: item.name)
        let newBuiltInID = newCategory?.builtInID
        let oldBuiltInID = oldCategory?.builtInID
        
        // Record override if category changed from classifier suggestion
        if item.name.isEmpty == false {
            if let newCat = newCategory {
                // If it's different from what classifier would suggest, record override
                let classifierCategory = Category(builtInID: classified) ?? Category(id: classified.rawValue, name: classified.displayName, isBuiltIn: true)
                if newCat.builtInID != classified || (newCat.isBuiltIn && classifierCategory.builtInID != classified) {
                    OverrideStore.record(name: item.name, category: newCat, into: context)
                    overrideMessage = "Remembered: \(item.name) → \(newCat.name)"
                    showOverrideConfirmation = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                        showOverrideConfirmation = false
                    }
                }
            }
        }
    }
}

struct CategoryPicker: View {
    @Binding var selectedCategory: Category?
    @Query(sort: \Category.order) private var categories: [Category]
    
    var body: some View {
        Menu {
            ForEach(categories) { category in
                Button(action: {
                    selectedCategory = category
                }) {
                    Text(category.name)
                }
            }
            if categories.isEmpty {
                ForEach(SeedCategories.make()) { category in
                    Button(action: {
                        selectedCategory = category
                    }) {
                        Text(category.name)
                    }
                }
            }
        } label: {
            HStack {
                Text(selectedCategory?.name ?? "Select Category")
                    .font(Jost.body(size: 17))
                    .foregroundColor(selectedCategory == nil ? Theme.color.secondary : Theme.color.ink)
                Spacer()
                Image(systemName: "chevron.down")
                    .foregroundColor(Theme.color.ink.opacity(0.5))
            }
            .frame(height: 44)
            .padding(.horizontal, Theme.space(1))
            .background(Theme.color.base)
            .cornerRadius(Theme.radius)
        }
    }
}

struct LineItemEditor: View {
    @Bindable var item: LineItem
    var onCategoryChanged: ((Category?, Category?) -> Void)?
    @State private var previousCategory: Category?
    
    var body: some View {
        VStack(spacing: Theme.space(1)) {
            TextField("Item Name", text: $item.name)
                .font(Jost.body(size: 17))
                .frame(height: 44)
                .padding(.horizontal, Theme.space(1))
                .background(Theme.color.base)
                .cornerRadius(Theme.radius)
            
            HStack(spacing: Theme.space(1)) {
                VStack(spacing: Theme.space(1)) {
                    HStack {
                        Text("Qty")
                            .font(Jost.body(size: 14))
                        Spacer()
                    }
                    TextField("Qty", text: Binding(
                        get: { formatDecimal(item.quantity) },
                        set: { item.quantity = Money.parse($0, currency: "USD") ?? item.quantity }
                    ))
                    .font(Jost.body(size: 17))
                    .keyboardType(.decimalPad)
                    .frame(height: 44)
                    .padding(.horizontal, Theme.space(1))
                    .background(Theme.color.base)
                    .cornerRadius(Theme.radius)
                }
                .frame(maxWidth: .infinity)
                
                VStack(spacing: Theme.space(1)) {
                    HStack {
                        Text("Unit Price")
                            .font(Jost.body(size: 14))
                        Spacer()
                    }
                    TextField("Unit Price", text: Binding(
                        get: { formatDecimal(item.unitPrice) },
                        set: { item.unitPrice = Money.parse($0, currency: "USD") ?? item.unitPrice }
                    ))
                    .font(Jost.body(size: 17))
                    .keyboardType(.decimalPad)
                    .frame(height: 44)
                    .padding(.horizontal, Theme.space(1))
                    .background(Theme.color.base)
                    .cornerRadius(Theme.radius)
                }
                .frame(maxWidth: .infinity)
            }
            
            VStack(spacing: Theme.space(1)) {
                HStack {
                    Text("Category")
                        .font(Jost.body(size: 14))
                    Spacer()
                }
                CategoryPicker(selectedCategory: $item.category)
                    .onChange(of: item.category) { oldValue, newValue in
                        if previousCategory != nil || oldValue != nil || newValue != nil {
                            if previousCategory?.persistentModelID != newValue?.persistentModelID {
                                onCategoryChanged?(previousCategory, newValue)
                                previousCategory = newValue
                            }
                        }
                    }
                    .onAppear {
                        previousCategory = item.category
                    }
            }
        }
        .padding(.vertical, Theme.space(1))
    }
    
    private func formatDecimal(_ value: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 2
        formatter.minimumFractionDigits = 0
        return formatter.string(from: value as NSDecimalNumber) ?? "0"
    }
}

extension Category {
    convenience init?(builtInID: CategoryID) {
        self.init(id: builtInID.rawValue, name: builtInID.displayName, isBuiltIn: true, order: CategoryID.allCases.firstIndex(of: builtInID) ?? 0)
    }
}
