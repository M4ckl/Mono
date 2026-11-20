import Foundation
import SwiftData

/// SwiftData-backed `ExpenseRepository`. Converts to the block's currency and rounds to cents on add.
/// Every write is saved immediately.
final class SwiftDataExpenseRepository: ExpenseRepository {
    private let context: ModelContext
    private let converter: any CurrencyConverter

    init(context: ModelContext, converter: any CurrencyConverter) {
        self.context = context
        self.converter = converter
    }

    func add(amount: Decimal, in currency: Currency, name: String?, to block: SpendingBlock, at date: Date) throws {
        guard let target = block.currencyCode else { throw PersistenceError.unknownCurrency(block.currency) }
        let converted = (amount * converter.rate(from: currency, to: target)).roundedToCents()
        guard converted > 0 else { throw PersistenceError.amountTooSmall(target) }
        guard converted <= ExchangeRate.maxConvertedAmount else { throw PersistenceError.conversionTooLarge }
        context.insert(ExpenseTransaction(
            amount: converted,
            name: name.flatMap(ExpenseName.normalized),
            date: date,
            timeZone: .current,
            block: block
        ))
        try context.saveOrRollback()
    }

    func delete(_ transaction: ExpenseTransaction) throws {
        context.delete(transaction)
        try context.saveOrRollback()
    }
}
