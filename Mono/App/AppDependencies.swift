import Foundation
import Observation
import SwiftData

@Observable
final class AppDependencies {
    let blocks: any BlockRepository
    let expenses: any ExpenseRepository
    let converter: any CurrencyConverter
    /// The user's rates when `converter` takes them (the app); `nil` with a fixed converter (tests).
    private let userRates: UserRatesConverter?
    let settings: any SettingsStore
    /// `nil` when the widget isn't fed (UI tests on an in-memory store).
    let widgetSync: WidgetSync?
    let eraser: DataEraser
    /// `nil` in UI tests (no iCloud): Settings hides iCloud Backup.
    let cloudBackup: CloudBackup?
    
    init(
        blocks: any BlockRepository,
        expenses: any ExpenseRepository,
        converter: any CurrencyConverter,
        settings: any SettingsStore = UserDefaultsSettingsStore(),
        cloudBackup: CloudBackup? = nil,
        widgetSync: WidgetSync? = nil,
        backupsStoreURL: URL? = nil
    ) {
        self.blocks = blocks
        self.expenses = expenses
        self.converter = converter
        self.userRates = converter as? UserRatesConverter
        self.settings = settings
        self.cloudBackup = cloudBackup
        self.widgetSync = widgetSync
        self.eraser = DataEraser(blocks: blocks, storeURL: backupsStoreURL)
    }
    
    /// Settings → Currencies saved new rates: every later conversion uses them, and the widget is rebuilt.
    func applyExchangeRates(_ rates: ExchangeRates) {
        userRates?.update(rates)
        widgetSync?.scheduleRefresh()
    }

    /// The app's SwiftData-backed setup with the static exchange rates and the user's own on top. `isPersistent` (the real on-disk
    /// store, not UI tests) feeds the widget and lets Erase All Data remove the store's backups.
    convenience init(context: ModelContext, isPersistent: Bool = true) {
        let settings = UserDefaultsSettingsStore()
        let converter = UserRatesConverter(rates: settings.exchangeRates)
        self.init(
            blocks: SwiftDataBlockRepository(context: context),
            expenses: SwiftDataExpenseRepository(context: context, converter: converter),
            converter: converter,
            settings: settings,
            cloudBackup: isPersistent
                ? CloudBackup(data: DataBackup(context: context), store: CloudKitBackupStore(), settings: settings)
                : nil,
            widgetSync: isPersistent ? WidgetSync(context: context, settings: settings, converter: converter) : nil,
            backupsStoreURL: isPersistent ? ModelContainer.defaultStoreURL : nil
        )
    }
}
