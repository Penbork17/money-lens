import SwiftUI

@main
struct MoneyLensApp: App {
    @StateObject private var settings = AppSettings.shared
    
    var body: some Scene {
        WindowGroup {
            if settings.hasOnboarded {
                LaunchView()
            } else {
                OnboardingView()
            }
        }
    }
}
