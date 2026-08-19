import SwiftUI
import SwiftData

@Observable
final class AddExpenseViewModel {
    var amountString: String = ""
    var selectedBlock: SpendingBlock?

    var parsedAmount: Double? {
        let sanitized = amountString.replacingOccurrences(of: ",", with: ".")
        return Double(sanitized)
    }

    var canSave: Bool {
        guard let amount = parsedAmount else { return false }
        return amount > 0 && selectedBlock != nil
    }

    func setupInitialState(with blocks: [SpendingBlock]) {
        if selectedBlock == nil {
            selectedBlock = blocks.first
        }
    }

    func createTransaction() -> ExpenseTransaction? {
        guard let amount = parsedAmount, amount > 0, let block = selectedBlock else { return nil }
        
        let transaction = ExpenseTransaction(amount: amount, date: Date())
        transaction.block = block
        return transaction
    }
}
