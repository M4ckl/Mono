import Foundation

/// Persistence for expenses. Amounts are stored in the block's currency.
protocol ExpenseRepository {
    func add(amount: Double, in currency: Currency, to block: SpendingBlock, at date: Date) throws
    func delete(_ transaction: ExpenseTransaction) throws
}
