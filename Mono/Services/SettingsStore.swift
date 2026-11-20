import Foundation

/// User settings: the main currencies (shown in every currency picker) and the user's exchange rates, the app
/// language, the glass look, the widget and iCloud Backup.
protocol SettingsStore: AnyObject {
    var mainCurrencies: [Currency] { get set }
    var exchangeRates: ExchangeRates { get set }
    /// Dark mode only: lighter glass cards and gray blocks.
    var usesLighterGlass: Bool { get set }
    var language: AppLanguage { get set }
    var widget: WidgetSettings { get set }
    var cloudBackup: CloudBackupSettings { get set }
}

/// iCloud Backup: the daily automatic backup (off until the user turns it on), when this iPhone last backed up,
/// and whether the automatic backup is paused because iCloud holds much more than this iPhone.
nonisolated struct CloudBackupSettings: Equatable, Sendable {
    var isAutomatic = false
    var lastBackupAt: Date?
    var isAutomaticPaused = false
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

    /// The currency new blocks, entries and the widget start with.
    static func primary(of currencies: [Currency]) -> Currency {
        currencies.first ?? .pln
    }

    static func encode(_ currencies: [Currency]) -> String {
        currencies.map(\.rawValue).joined(separator: ",")
    }
}

extension SettingsStore {
    var defaultCurrency: Currency { MainCurrencies.primary(of: mainCurrencies) }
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

    var exchangeRates: ExchangeRates {
        get { ExchangeRates(storageValue: defaults.string(forKey: AppStorageKeys.exchangeRates), defaultBase: defaultCurrency) }
        set { defaults.set(newValue.storageValue, forKey: AppStorageKeys.exchangeRates) }
    }

    var usesLighterGlass: Bool {
        get { defaults.bool(forKey: AppStorageKeys.lighterGlass) }
        set { defaults.set(newValue, forKey: AppStorageKeys.lighterGlass) }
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

    var widget: WidgetSettings {
        get {
            WidgetSettings(
                small: .init(storageValue: defaults.string(forKey: AppStorageKeys.widgetSmallSource)),
                medium: .init(storageValue: defaults.string(forKey: AppStorageKeys.widgetMediumSource)),
                largeBlockIDs: (defaults.string(forKey: AppStorageKeys.widgetLargeBlocks) ?? "")
                    .split(separator: ",")
                    .compactMap { UUID(uuidString: String($0)) },
                currency: defaults.string(forKey: AppStorageKeys.widgetCurrency).flatMap(Currency.init),
                theme: defaults.string(forKey: AppStorageKeys.widgetTheme).flatMap(WidgetSettings.Theme.init) ?? .system
            )
        }
        set {
            defaults.set(newValue.small.storageValue, forKey: AppStorageKeys.widgetSmallSource)
            defaults.set(newValue.medium.storageValue, forKey: AppStorageKeys.widgetMediumSource)
            defaults.set(newValue.largeBlockIDs.map(\.uuidString).joined(separator: ","), forKey: AppStorageKeys.widgetLargeBlocks)
            defaults.set(newValue.currency?.rawValue, forKey: AppStorageKeys.widgetCurrency)
            defaults.set(newValue.theme.rawValue, forKey: AppStorageKeys.widgetTheme)
        }
    }

    var cloudBackup: CloudBackupSettings {
        get {
            CloudBackupSettings(
                isAutomatic: defaults.bool(forKey: AppStorageKeys.cloudBackupAutomatic),
                lastBackupAt: defaults.object(forKey: AppStorageKeys.cloudBackupLastDate) as? Date,
                isAutomaticPaused: defaults.bool(forKey: AppStorageKeys.cloudBackupAutomaticPaused)
            )
        }
        set {
            defaults.set(newValue.isAutomatic, forKey: AppStorageKeys.cloudBackupAutomatic)
            defaults.set(newValue.lastBackupAt, forKey: AppStorageKeys.cloudBackupLastDate)
            defaults.set(newValue.isAutomaticPaused, forKey: AppStorageKeys.cloudBackupAutomaticPaused)
        }
    }
}
