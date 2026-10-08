import Foundation
import SwiftData

/// SwiftData-backed `ExpenseRepository`. Converts to the block's currency and rounds to cents on add.
final class SwiftDataExpenseRepository: ExpenseRepository {
    private let context: ModelContext
    private let converter: any CurrencyConverter
    
    init(context: ModelContext, converter: any CurrencyConverter) {
        self.context = context
        self.converter = converter
    }
    
    func add(amount: Double, in currency: Currency, to block: SpendingBlock, at date: Date) throws {
        let rate = NSDecimalNumber(decimal: converter.rate(from: currency, to: block.currencyCode)).doubleValue
        let converted = (amount * rate).roundedToCents()
        context.insert(ExpenseTransaction(amount: converted, date: date, block: block))
    }
    
    func delete(_ transaction: ExpenseTransaction) throws {
        context.delete(transaction)
        try context.save()
    }
}
