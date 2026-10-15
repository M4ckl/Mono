import Foundation

/// User settings: the main currencies (shown in every currency picker) and the app language.
protocol SettingsStore: AnyObject {
    var mainCurrencies: [Currency] { get set }
    var language: AppLanguage { get set }
}

/// Bounds and the stored format of the main-currency selection.
nonisolated enum MainCurrencies {
    static let allowedCount = 3...5
    static let defaults: [Currency] = [.pln, .usd, .eur]

    /// Comma-separated codes; unknown codes and duplicates are dropped, and a selection outside
    /// `allowedCount` falls back to `defaults`.
    static func decode(_ raw: String?) -> [Currency] {
        guard let raw else { return defaults }
        var result: [Currency] = []
        for code in raw.split(separator: ",") {
            if let currency = Currency(rawValue: String(code)), !result.contains(currency) {
                result.append(currency)
            }
        }
        return allowedCount.contains(result.count) ? result : defaults
    }

    static func encode(_ currencies: [Currency]) -> String {
        currencies.map(\.rawValue).joined(separator: ",")
    }
}

/// `UserDefaults`-backed store. Views read the same keys with `@AppStorage`, so changes show up live.
final class UserDefaultsSettingsStore: SettingsStore {
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var mainCurrencies: [Currency] {
        get { MainCurrencies.decode(defaults.string(forKey: AppStorageKeys.mainCurrencies)) }
        set { defaults.set(MainCurrencies.encode(newValue), forKey: AppStorageKeys.mainCurrencies) }
    }

    /// SwiftUI text follows the `locale` environment at once; `AppleLanguages` makes `String(localized:)`
    /// (error messages) match from the next launch.
    var language: AppLanguage {
        get { defaults.string(forKey: AppStorageKeys.appLanguage).flatMap(AppLanguage.init) ?? .system }
        set {
            defaults.set(newValue.rawValue, forKey: AppStorageKeys.appLanguage)
            if newValue == .system {
                defaults.removeObject(forKey: Self.appleLanguages)
            } else {
                defaults.set([newValue.rawValue], forKey: Self.appleLanguages)
            }
        }
    }

    private static let appleLanguages = "AppleLanguages"
}
