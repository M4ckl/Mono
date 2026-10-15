import Foundation
import Observation
import os

/// A block's transactions: the latest few (Edit block) and the full sorted history. Edit block and
/// History share one instance, so deleting works the same in both.
@Observable
final class TransactionHistoryViewModel {
    var sortOrder: TransactionSortOrder = .date
    /// A failed save, shown in an alert; cleared when the alert closes.
    var errorMessage: String?
    let block: SpendingBlock
    private let expenses: any ExpenseRepository

    static let recentLimit = 5

    init(block: SpendingBlock, expenses: any ExpenseRepository) {
        self.block = block
        self.expenses = expenses
    }

    var transactions: [ExpenseTransaction] {
        TransactionSorting.sorted(block.transactions, by: sortOrder)
    }

    /// Newest first, whatever `sortOrder` the history uses.
    var recent: [ExpenseTransaction] {
        Array(TransactionSorting.sorted(block.transactions, by: .date).prefix(Self.recentLimit))
    }

    /// Deletes one transaction; returns `false` so the row can restore itself on failure.
    @discardableResult
    func delete(_ transaction: ExpenseTransaction) -> Bool {
        do {
            try expenses.delete(transaction)
            return true
        } catch {
            Logger.persistence.error("Delete transaction failed: \(error)")
            errorMessage = error.userMessage
            return false
        }
    }
}
