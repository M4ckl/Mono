import Foundation
import Observation
import SwiftData

@Observable
final class AppDependencies {
    let blocks: any BlockRepository
    let expenses: any ExpenseRepository
    let converter: any CurrencyConverter
    let settings: any SettingsStore
    
    init(
        blocks: any BlockRepository,
        expenses: any ExpenseRepository,
        converter: any CurrencyConverter,
        settings: any SettingsStore = UserDefaultsSettingsStore()
    ) {
        self.blocks = blocks
        self.expenses = expenses
        self.converter = converter
        self.settings = settings
    }
    
    /// The app's SwiftData-backed setup with the static exchange rates.
    convenience init(context: ModelContext) {
        let converter = StaticRatesConverter()
        self.init(
            blocks: SwiftDataBlockRepository(context: context),
            expenses: SwiftDataExpenseRepository(context: context, converter: converter),
            converter: converter
        )
    }
}
