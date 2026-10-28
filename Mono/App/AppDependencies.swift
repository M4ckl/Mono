import Foundation
import Observation
import SwiftData

@Observable
final class AppDependencies {
    let blocks: any BlockRepository
    let expenses: any ExpenseRepository
    let converter: any CurrencyConverter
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
        self.settings = settings
        self.cloudBackup = cloudBackup
        self.widgetSync = widgetSync
        self.eraser = DataEraser(blocks: blocks, storeURL: backupsStoreURL)
    }
    
    /// The app's SwiftData-backed setup with the static exchange rates. `isPersistent` (the real on-disk
    /// store, not UI tests) feeds the widget and lets Erase All Data remove the store's backups.
    convenience init(context: ModelContext, isPersistent: Bool = true) {
        let converter = StaticRatesConverter()
        let settings = UserDefaultsSettingsStore()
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
