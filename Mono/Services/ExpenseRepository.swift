import Foundation

/// Persistence for expenses. Amounts are stored in the block's currency.
protocol ExpenseRepository {
    /// `name` is stored through `ExpenseName.normalized` (blank → `nil`).
    func add(amount: Decimal, in currency: Currency, name: String?, to block: SpendingBlock, at date: Date) throws
    func delete(_ transaction: ExpenseTransaction) throws
}

