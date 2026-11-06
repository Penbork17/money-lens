import SwiftUI
import SwiftData

struct DashboardView: View {
    @Query(sort: \Receipt.date, order: .reverse) private var receipts: [Receipt]
    @State private var period: SpendingPeriod = .month
    @State private var showManualEntry = false
    @State private var showAllCategories = false
    @State private var showBudgets = false
    @State private var showInbox = false
    @Query private var budgets: [Budget]
    @Query(filter: #Predicate<LineItem> { $0.needsReview == true }) private var unsureItems: [LineItem]
    var onScan: () -> Void = {}


    // MARK: Data

    private var periodReceipts: [Receipt] {
        period.receipts(receipts, in: period.interval(containing: .now))
    }

    private var totals: [CurrencyTotal] {
        DashboardStats.totalsByCurrency(periodReceipts)
    }

    /// The currency the headline and chart use: the default one if it has
    /// spending, else whichever currency has the most.
    private var mainCurrency: String {
        let preferred = AppSettings.shared.defaultCurrencyCode
        if totals.contains(where: { $0.currency == preferred }) || totals.isEmpty { return preferred }
        return totals.max { $0.total < $1.total }?.currency ?? preferred
    }

    private var mainTotal: Decimal {
        totals.first { $0.currency == mainCurrency }?.total ?? 0
    }

    private var otherTotals: [CurrencyTotal] {
        totals.filter { $0.currency != mainCurrency }
    }

    private var categoryTotals: [CategoryTotal] {
        DashboardStats.categoryTotals(periodReceipts).filter { $0.currency == mainCurrency && $0.total > 0 }
    }

    private var comparison: PeriodComparison? {
        PeriodComparison.make(receipts, period: period, currency: mainCurrency)
    }

    private var limits: [String: Decimal] { BudgetMath.limits(budgets) }

    /// Budgets are monthly, so they only show on the Month view.
    private var overallBudget: BudgetStatus? {
        guard period == .month else { return nil }
        return BudgetStatus.make(spent: mainTotal, limit: limits[Budget.overallKey])
    }

    private func budget(for entry: CategoryTotal) -> BudgetStatus? {
        guard period == .month, let id = entry.category?.id else { return nil }
        return BudgetStatus.make(spent: entry.total, limit: limits[id])
    }

    private var recentReceipts: [Receipt] {
        Array(periodReceipts.prefix(8))
    }

    // MARK: Body

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.space(3)) {
                header
                periodPicker
                heroCard
                if !unsureItems.isEmpty { inboxCard }
                if receipts.isEmpty {
                    emptyState
                } else {
                    if !categoryTotals.isEmpty { breakdownCard }
                    recentCard
                }
            }
            .padding(.horizontal, Theme.space(2))
            .padding(.bottom, Theme.space(4))
        }
        .themedBackground()
        .statusBarBacking()
        .sheet(isPresented: $showManualEntry) {
            NavigationStack { ManualEntryView() }
        }
        .sheet(isPresented: $showBudgets) {
            NavigationStack {
                BudgetsView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showBudgets = false }
                                .foregroundStyle(Theme.color.ink)
                        }
                    }
            }
        }
        .sheet(isPresented: $showInbox) {
            NavigationStack { NeedsReviewView() }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            LensMark()
                .frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: 0) {
                Text(greeting)
                    .font(Jost.caption())
                    .foregroundStyle(Theme.color.secondary)
                Text("Money Lens")
                    .font(Jost.title(size: 24))
                    .foregroundStyle(Theme.color.ink)
            }
            Spacer()
            Button { showManualEntry = true } label: {
                Image(systemName: "square.and.pencil")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Theme.color.ink)
                    .frame(width: 44, height: 44)
                    .background(Theme.color.surface, in: Circle())
            }
            .accessibilityLabel("Add manually")
        }
        .padding(.top, Theme.space(1))
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: .now)
        switch hour {
        case 5..<12: return "Magandang umaga"
        case 12..<18: return "Magandang hapon"
        default: return "Magandang gabi"
        }
    }

    private var periodPicker: some View {
        HStack(spacing: 6) {
            ForEach(SpendingPeriod.allCases) { option in
                let selected = option == period
                Button {
                    withAnimation(.easeOut(duration: 0.2)) { period = option }
                } label: {
                    Text(option.title)
                        .font(Jost.headline(size: 15))
                        .foregroundStyle(selected ? Theme.color.onPrimary : Theme.color.secondary)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(selected ? Theme.color.primary : Color.clear, in: Capsule())
                }
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Theme.color.surface, in: Capsule())
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: Theme.space(2)) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Spent \(period.phrase)")
                    .font(Jost.body(size: 15))
                    .foregroundStyle(Theme.color.onHeroSecondary)
                Text(Money.format(mainTotal, currencyCode: mainCurrency))
                    .font(Jost.display(size: 42))
                    .foregroundStyle(Theme.color.onHero)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .contentTransition(.numericText())
                ForEach(otherTotals) { entry in
                    Text("+ " + Money.format(entry.total, currencyCode: entry.currency))
                        .font(Jost.body(size: 15))
                        .foregroundStyle(Theme.color.onHeroSecondary)
                }
                if let line = comparisonLine {
                    HStack(spacing: 6) {
                        Image(systemName: line.up ? "arrow.up.right" : "arrow.down.right")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Theme.color.primary)
                        Text(line.text)
                            .font(Jost.body(size: 15))
                            .foregroundStyle(Theme.color.onHeroSecondary)
                    }
                    .padding(.top, 4)
                }
            }
            .accessibilityElement(children: .combine)

            if let status = overallBudget {
                heroBudget(status)
            } else if period == .month, receipts.isEmpty == false {
                Button { showBudgets = true } label: {
                    Label("Set a monthly budget", systemImage: "target")
                        .font(Jost.headline(size: 15))
                        .foregroundStyle(Theme.color.onHero)
                        .frame(minHeight: 44)
                }
            }

            Button(action: onScan) {
                Label("Scan a receipt", systemImage: "doc.viewfinder")
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(Theme.space(3))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.color.hero, in: RoundedRectangle(cornerRadius: Theme.cardRadius + 4, style: .continuous))
        .overlay(alignment: .topTrailing) {
            LensMark(style: .onDark)
                .frame(width: 120, height: 120)
                .opacity(0.08)
                .offset(x: 18, y: -14)
                .clipped()
                .accessibilityHidden(true)
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius + 4, style: .continuous))
    }

    private func heroBudget(_ status: BudgetStatus) -> some View {
        Button { showBudgets = true } label: {
            VStack(alignment: .leading, spacing: 8) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.color.onHero.opacity(0.15))
                        Capsule().fill(status.level == .comfortable ? Theme.color.primary : Theme.color.accent)
                            .frame(width: max(6, geo.size.width * min(1, status.fraction)))
                    }
                }
                .frame(height: 8)
                HStack {
                    Text(status.remaining >= 0
                         ? "\(Money.format(status.remaining, currencyCode: mainCurrency)) left"
                         : "\(Money.format(-status.remaining, currencyCode: mainCurrency)) over budget")
                        .font(Jost.headline(size: 15))
                        .foregroundStyle(Theme.color.onHero)
                    Spacer()
                    Text("of \(Money.format(status.limit, currencyCode: mainCurrency))")
                        .font(Jost.body(size: 15))
                        .foregroundStyle(Theme.color.onHeroSecondary)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Budget: \(Int((status.fraction * 100).rounded())) percent used. Edit budgets.")
    }

    private var inboxCard: some View {
        Button { showInbox = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "questionmark.circle.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(Theme.color.warning)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(unsureItems.count) item\(unsureItems.count == 1 ? "" : "s") need\(unsureItems.count == 1 ? "s" : "") a look")
                        .font(Jost.headline())
                        .foregroundStyle(Theme.color.ink)
                    Text("Money Lens wasn't sure where these go. One tap each.")
                        .font(Jost.caption(size: 13))
                        .foregroundStyle(Theme.color.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.color.secondary)
            }
            .padding(Theme.space(2))
            .background(Theme.color.warningFill, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var comparisonLine: (text: String, up: Bool)? {
        guard let comparison, let change = comparison.change, period != .all else { return nil }
        let percent = Int((abs(change) * 100).rounded())
        let previous = period == .week ? "last week" : period == .month ? "last month" : "last year"
        if percent == 0 { return ("About the same as \(previous)", false) }
        return ("\(percent)% \(change > 0 ? "more" : "less") than \(previous)", change > 0)
    }

    // MARK: Breakdown

    private var breakdownCard: some View {
        let shown = showAllCategories ? categoryTotals : Array(categoryTotals.prefix(5))
        return VStack(alignment: .leading, spacing: Theme.space(1)) {
            SectionTitle(text: "Where it went", trailing: "\(categoryTotals.count) categories")
            Card {
                VStack(alignment: .leading, spacing: Theme.space(2)) {
                    SpendingBar(slices: categoryTotals.map { (Theme.categoryColor($0.category), $0.total) })
                        .frame(height: 14)
                        .accessibilityHidden(true)
                    ForEach(shown) { entry in
                        categoryRow(entry)
                    }
                    if categoryTotals.count > 5 {
                        Button(showAllCategories ? "Show less" : "Show all \(categoryTotals.count)") {
                            withAnimation(.easeOut(duration: 0.2)) { showAllCategories.toggle() }
                        }
                        .font(Jost.headline(size: 15))
                        .foregroundStyle(Theme.color.ink)
                        .frame(maxWidth: .infinity, minHeight: 44)
                    }
                }
            }
        }
    }

    private func categoryRow(_ entry: CategoryTotal) -> some View {
        let budget = budget(for: entry)
        let share = budget.map { min(1, $0.fraction) }
            ?? (mainTotal > 0 ? NSDecimalNumber(decimal: entry.total / mainTotal).doubleValue : 0)
        let barColor = budget.map { $0.level == .comfortable ? Theme.categoryColor(entry.category) : Theme.color.danger }
            ?? Theme.categoryColor(entry.category)
        let caption = budget.map { "of " + Money.format($0.limit, currencyCode: entry.currency) }
            ?? "\(Int((share * 100).rounded()))%"
        return HStack(spacing: 12) {
            CategoryIcon(category: entry.category, size: 40)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(entry.categoryName)
                        .font(Jost.body())
                        .foregroundStyle(Theme.color.ink)
                        .lineLimit(1)
                    Spacer()
                    Text(Money.format(entry.total, currencyCode: entry.currency))
                        .font(Jost.headline())
                        .foregroundStyle(Theme.color.ink)
                }
                HStack(spacing: 8) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Theme.color.surfaceAlt)
                            Capsule().fill(barColor)
                                .frame(width: max(4, geo.size.width * share))
                        }
                    }
                    .frame(height: 6)
                    Text(caption)
                        .font(Jost.caption(size: 13))
                        .foregroundStyle(budget?.level == .over ? Theme.color.danger : Theme.color.secondary)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Recent

    private var recentCard: some View {
        VStack(alignment: .leading, spacing: Theme.space(1)) {
            SectionTitle(text: "Recent receipts", trailing: recentReceipts.isEmpty ? nil : "\(periodReceipts.count) \(period.phrase)")
            Card(padding: 8) {
                if recentReceipts.isEmpty {
                    Text("Nothing \(period.phrase) yet.")
                        .font(Jost.body())
                        .foregroundStyle(Theme.color.secondary)
                        .frame(maxWidth: .infinity, minHeight: 64)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(recentReceipts.enumerated()), id: \.element.id) { index, receipt in
                            NavigationLink(value: receipt) { ReceiptRow(receipt: receipt) }
                                .buttonStyle(.plain)
                            if index < recentReceipts.count - 1 {
                                Divider().overlay(Theme.color.hairline).padding(.leading, 64)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: Empty

    private var emptyState: some View {
        Card(padding: Theme.space(3)) {
            VStack(spacing: Theme.space(2)) {
                LensMark()
                    .frame(width: 88, height: 88)
                    .padding(.top, Theme.space(1))
                Text("Every resibo, sorted")
                    .font(Jost.title(size: 22))
                    .foregroundStyle(Theme.color.ink)
                Text("Scan a receipt from SM, Puregold, 7-Eleven, Mercury Drug, Jollibee or anywhere else. Money Lens reads each item and files it under the right category.")
                    .font(Jost.body(size: 15))
                    .foregroundStyle(Theme.color.secondary)
                    .multilineTextAlignment(.center)
                Button("Add one manually") { showManualEntry = true }
                    .buttonStyle(SecondaryButtonStyle())
            }
            .frame(maxWidth: .infinity)
        }
    }
}

/// One horizontal bar split into category-coloured segments.
struct SpendingBar: View {
    let slices: [(Color, Decimal)]

    var body: some View {
        GeometryReader { geo in
            let total = slices.reduce(Decimal(0)) { $0 + $1.1 }
            let gap: CGFloat = 3
            let usable = max(0, geo.size.width - gap * CGFloat(max(0, slices.count - 1)))
            HStack(spacing: gap) {
                ForEach(Array(slices.enumerated()), id: \.offset) { _, slice in
                    let fraction = total > 0 ? NSDecimalNumber(decimal: slice.1 / total).doubleValue : 0
                    Capsule()
                        .fill(slice.0)
                        .frame(width: max(4, usable * fraction))
                }
            }
        }
    }
}
