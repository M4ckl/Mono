import Foundation
import SwiftData

/// Settings → Backup: exports every block and expense to a `BackupArchive`, and restores one by replacing
/// all data in a single save (rolled back on failure). Ids are kept, so widget settings still match.
struct DataBackup {
    let context: ModelContext

    func makeArchive(now: Date = .now) throws -> BackupArchive {
        let blocks = try context.fetch(FetchDescriptor<SpendingBlock>(sortBy: SpendingBlock.displayOrder))
        return BackupArchive(
            createdAt: now,
            blocks: blocks.map { block in
                BackupArchive.Block(
                    id: block.id,
                    name: block.name,
                    currency: block.currency,
                    order: block.order,
                    createdAt: block.createdAt,
                    expenses: block.transactions.sorted { $0.date < $1.date }.map { expense in
                        BackupArchive.Expense(
                            id: expense.id,
                            amount: BackupArchive.text(for: expense.amount),
                            name: expense.name,
                            date: expense.date,
                            timeZoneID: expense.timeZoneID
                        )
                    }
                )
            }
        )
    }

    /// Replaces every block and expense with the archive's. Returns the number of restored expenses.
    @discardableResult
    func restore(_ archive: BackupArchive) throws -> Int {
        for block in try context.fetch(FetchDescriptor<SpendingBlock>()) {
            context.delete(block)
        }
        for (index, saved) in archive.blocks.sorted(by: { ($0.order, $0.createdAt) < ($1.order, $1.createdAt) }).enumerated() {
            guard let name = BlockName.normalized(saved.name),
                  let currency = Currency(rawValue: saved.currency) else {
                context.rollback()
                throw BackupError.invalidContent
            }
            let block = SpendingBlock(name: name, currency: currency, order: index, createdAt: saved.createdAt)
            block.id = saved.id
            context.insert(block)
            for expense in saved.expenses {
                guard let amount = BackupArchive.amount(from: expense.amount) else {
                    context.rollback()
                    throw BackupError.invalidContent
                }
                let transaction = ExpenseTransaction(
                    amount: amount,
                    name: expense.name.flatMap(ExpenseName.normalized),
                    date: expense.date,
                    block: block
                )
                transaction.id = expense.id
                transaction.timeZoneID = expense.timeZoneID
                context.insert(transaction)
            }
        }
        try context.saveOrRollback()
        return archive.expenseCount
    }
}
