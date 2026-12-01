import SwiftUI
import SwiftData
import UIKit

@main
struct MoneyLensApp: App {
    @StateObject private var settings = AppSettings.shared
    @AppStorage("appearance") private var appearance: AppAppearance = .system
    @State private var showRoot = false

    init() {
        Self.styleSystemBars()
    }

    var body: some Scene {
        WindowGroup {
            content
                .tint(Theme.color.tabTint)
                .buttonStyle(PressableButtonStyle())
                .preferredColorScheme(appearance.colorScheme)
                .modelContainer(for: [Receipt.self, LineItem.self, Category.self, Override.self, LearnedStore.self, Budget.self, TrainingExample.self])
        }
    }

    @ViewBuilder
    private var content: some View {
        if showRoot {
            RootView()
                .transition(.opacity)
        } else {
            LaunchView()
                .task { await showRootAfterLaunch() }
        }
    }

    @MainActor
    private func showRootAfterLaunch() async {
        try? await Task.sleep(for: .milliseconds(700))
        withAnimation(.easeOut(duration: 0.3)) { showRoot = true }
    }

    /// Jost and the warm palette in UIKit-drawn chrome (tab and nav bars).
    private static func styleSystemBars() {
        let background = UIColor(Theme.color.background)
        let ink = UIColor(Theme.color.ink)
        let secondary = UIColor(Theme.color.secondary)

        let tab = UITabBarAppearance()
        tab.configureWithOpaqueBackground()
        tab.backgroundColor = background
        tab.shadowColor = UIColor(Theme.color.hairline)
        let tabFont = UIFont(name: "Jost", size: 11) ?? .systemFont(ofSize: 11)
        for item in [tab.stackedLayoutAppearance, tab.inlineLayoutAppearance, tab.compactInlineLayoutAppearance] {
            item.normal.iconColor = secondary
            item.normal.titleTextAttributes = [.foregroundColor: secondary, .font: tabFont]
            item.selected.titleTextAttributes = [.foregroundColor: UIColor(Theme.color.tabTint), .font: tabFont]
        }
        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab

        let nav = UINavigationBarAppearance()
        nav.configureWithTransparentBackground()
        nav.backgroundColor = background
        nav.titleTextAttributes = [.foregroundColor: ink, .font: UIFont.jost(size: 17, weight: 500)]
        nav.largeTitleTextAttributes = [.foregroundColor: ink, .font: UIFont.jost(size: 32, weight: 600)]
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().tintColor = ink
    }
}

private extension UIFont {
    /// Jost ships as one variable font, so weight is set on its `wght` axis
    /// (trait weights are ignored by variable fonts).
    static func jost(size: CGFloat, weight: CGFloat) -> UIFont {
        let wghtAxis = 0x77676874 // 'wght'
        let descriptor = UIFontDescriptor(fontAttributes: [
            .name: "Jost",
            UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): [wghtAxis: weight],
        ])
        return UIFont(descriptor: descriptor, size: size)
    }
}
