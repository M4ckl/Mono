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
    
    init(
        blocks: any BlockRepository,
        expenses: any ExpenseRepository,
        converter: any CurrencyConverter,
        settings: any SettingsStore = UserDefaultsSettingsStore(),
        widgetSync: WidgetSync? = nil
    ) {
        self.blocks = blocks
        self.expenses = expenses
        self.converter = converter
        self.settings = settings
        self.widgetSync = widgetSync
    }
    
    /// The app's SwiftData-backed setup with the static exchange rates. `syncsWidget` writes the
    /// widget's snapshot after every save.
    convenience init(context: ModelContext, syncsWidget: Bool = true) {
        let converter = StaticRatesConverter()
        let settings = UserDefaultsSettingsStore()
        self.init(
            blocks: SwiftDataBlockRepository(context: context),
            expenses: SwiftDataExpenseRepository(context: context, converter: converter),
            converter: converter,
            settings: settings,
            widgetSync: syncsWidget ? WidgetSync(context: context, settings: settings, converter: converter) : nil
        )
    }
}
