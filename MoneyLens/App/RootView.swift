import SwiftUI
import SwiftData

enum AppTab: Hashable {
    case dashboard, capture, settings
}

struct RootView: View {
    @Environment(\.modelContext) private var context
    @StateObject private var router = AppRouter()

    var body: some View {
        TabView(selection: $router.selectedTab) {
            NavigationStack {
                DashboardView(onScan: { router.selectedTab = .capture })
                    .toolbar(.hidden, for: .navigationBar)
                    .navigationDestination(for: Receipt.self) { receipt in
                        ReviewView(receipt: receipt)
                    }
            }
            .tabItem { Label("Home", systemImage: "house.fill") }
            .tag(AppTab.dashboard)

            NavigationStack {
                CaptureView()
                    .toolbar(.hidden, for: .navigationBar)
            }
            .tabItem { Label("Scan", systemImage: "doc.viewfinder") }
            .tag(AppTab.capture)

            NavigationStack {
                SettingsView()
            }
            .tabItem { Label("Settings", systemImage: "gearshape.fill") }
            .tag(AppTab.settings)
        }
        .environmentObject(router)
        .task { seedCategoriesIfNeeded() }
    }

    private func seedCategoriesIfNeeded() {
        let existing = (try? context.fetch(FetchDescriptor<Category>())) ?? []
        SeedCategories.sync(existing) { context.insert($0) }
        try? context.save()
        #if DEBUG
        if DemoData.isRequested { DemoData.load(into: context) }
        #endif
    }
}
