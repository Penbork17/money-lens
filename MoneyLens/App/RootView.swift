import SwiftUI
import SwiftData

enum AppTab: Hashable {
    case dashboard, capture, settings
}

struct RootView: View {
    @Environment(\.modelContext) private var context
    @StateObject private var router = AppRouter()

    var body: some View {
        NavigationStack {
            TabView(selection: $router.selectedTab) {
                DashboardView(onScan: { router.selectedTab = .capture })
                    .tabItem { Label("Dashboard", systemImage: "chart.bar") }
                    .tag(AppTab.dashboard)

                CaptureView()
                    .tabItem { Label("Capture", systemImage: "camera") }
                    .tag(AppTab.capture)

                SettingsView()
                    .tabItem { Label("Settings", systemImage: "gear") }
                    .tag(AppTab.settings)
            }
            .navigationDestination(for: Receipt.self) { receipt in
                ReviewView(receipt: receipt)
            }
        }
        .environmentObject(router)
        .task { seedCategoriesIfNeeded() }
    }

    private func seedCategoriesIfNeeded() {
        let existing = (try? context.fetch(FetchDescriptor<Category>())) ?? []
        guard existing.isEmpty else { return }
        for category in SeedCategories.make() {
            context.insert(category)
        }
        try? context.save()
    }
}