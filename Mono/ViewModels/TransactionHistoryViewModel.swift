import Foundation
import Observation
import os

@Observable
final class TransactionHistoryViewModel {
    var sortOrder: TransactionSortOrder = .date
    let block: SpendingBlock
    private let expenses: any ExpenseRepository
    
    init(block: SpendingBlock, expenses: any ExpenseRepository) {
        self.block = block
        self.expenses = expenses
    }
    
    var transactions: [ExpenseTransaction] {
        TransactionSorting.sorted(block.transactions, by: sortOrder)
    }
    
    /// Deletes one transaction; returns `false` so the row can restore itself on failure.
    @discardableResult
    func delete(_ transaction: ExpenseTransaction) -> Bool {
        do {
            try expenses.delete(transaction)
            return true
        } catch {
            Logger.persistence.error("Delete transaction failed: \(error)")
            return false
        }
    }
}
