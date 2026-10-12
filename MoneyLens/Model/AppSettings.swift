import Foundation

@propertyWrapper
struct UserDefault<T> {
    let key: String
    let defaultValue: T

    init(_ key: String, defaultValue: T) {
        self.key = key
        self.defaultValue = defaultValue
    }

    var wrappedValue: T {
        get {
            return UserDefaults.standard.object(forKey: key) as? T ?? defaultValue
        }
        set {
            UserDefaults.standard.set(newValue, forKey: key)
        }
    }
}

final class AppSettings: ObservableObject {
    static let shared = AppSettings()
    
    @UserDefault("hasOnboarded", defaultValue: false)
    var hasOnboarded: Bool
    
    @UserDefault("defaultCurrencyCode", defaultValue: "PHP")
    var defaultCurrencyCode: String
    
    @UserDefault("historyCap", defaultValue: 0)
    var historyCap: Int
    
    private init() {}
}