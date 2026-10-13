import SwiftUI
import SwiftData

@main
struct MoneyLensApp: App {
    @StateObject private var settings = AppSettings.shared
    @State private var showRoot = false
    
    var body: some Scene {
        WindowGroup {
            content
                .tint(Theme.color.ink)
                .buttonStyle(PressableButtonStyle())
                .modelContainer(for: [Receipt.self, LineItem.self, Category.self, Override.self])
        }
    }

    @ViewBuilder
    private var content: some View {
        if settings.hasOnboarded {
            if showRoot {
                RootView()
            } else {
                LaunchView()
                    .task { await showRootAfterLaunch() }
            }
        } else {
            OnboardingView()
        }
    }
    
    @MainActor
    private func showRootAfterLaunch() async {
        try? await Task.sleep(for: .milliseconds(600))
        withAnimation(.easeOut(duration: 0.25)) { showRoot = true }
    }
}
