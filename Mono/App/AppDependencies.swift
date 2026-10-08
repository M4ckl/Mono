import Foundation
import Observation
import SwiftData

/// Composition root shared through the environment. Views build their view models from these protocols,
/// so previews and tests can inject fakes through `init(blocks:expenses:converter:)`.
@Observable
final class AppDependencies {
    let blocks: any BlockRepository
    let expenses: any ExpenseRepository
    let converter: any CurrencyConverter
    
    init(blocks: any BlockRepository, expenses: any ExpenseRepository, converter: any CurrencyConverter) {
        self.blocks = blocks
        self.expenses = expenses
        self.converter = converter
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
