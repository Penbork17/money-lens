import Foundation

/// Shared navigation state so any screen can drive the active tab — e.g. the
/// Review screen returning to the Dashboard after a receipt is confirmed.
final class AppRouter: ObservableObject {
    @Published var selectedTab: AppTab = .dashboard
}
