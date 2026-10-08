import Foundation
import Observation
import SwiftData
import os

@Observable
final class MonoMainViewModel {
    var amountString: String = ""
    var currency: Currency = .pln
    /// An ID, not the model: a block deleted elsewhere must not be read before `syncSelection` runs.
    private(set) var selectedBlockID: UUID? = nil
    
    var showTrends = false
    var showBlocks = false
    private(set) var showAdded = false
    private(set) var savedCount = 0
    
    private let blocks: any BlockRepository
    private let expenses: any ExpenseRepository
    private var addedResetTask: Task<Void, Never>?
    
    init(blocks: any BlockRepository, expenses: any ExpenseRepository) {
        self.blocks = blocks
        self.expenses = expenses
    }
    
    var parsedAmount: Double? {
        Double(amountString.replacingOccurrences(of: ",", with: "."))
    }
    
    /// Resolves the selection against the live `@Query` result.
    func selectedBlock(in blocks: [SpendingBlock]) -> SpendingBlock? {
        blocks.first { $0.id == selectedBlockID }
    }
    
    var canSave: Bool {
        guard let amount = parsedAmount else { return false }
        return amount > 0 && selectedBlockID != nil
    }
    
    func syncSelection(_ blocks: [SpendingBlock]) {
        if selectedBlock(in: blocks) != nil { return }
        selectBlock(blocks.first)
    }
    
    func selectBlock(_ block: SpendingBlock?) {
        selectedBlockID = block?.id
        if let block {
            currency = block.currencyCode
        }
    }
    
    func createBlock(name: String, currency: Currency) {
        do {
            try blocks.create(name: name, currency: currency)
        } catch {
            Logger.persistence.error("Create block failed: \(error)")
        }
    }
    
    @discardableResult
    func addExpense(in blocks: [SpendingBlock]) -> Bool {
        guard canSave, let amount = parsedAmount, let block = selectedBlock(in: blocks),
              block.modelContext != nil, !block.isDeleted else { return false }
        
        do {
            try expenses.add(amount: amount, in: currency, to: block, at: .now)
        } catch {
            Logger.persistence.error("Add expense failed: \(error)")
            return false
        }
        
        amountString = ""
        selectBlock(block)
        savedCount += 1
        
        showAdded = true
        addedResetTask?.cancel()
        addedResetTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(1.5)) } catch { return }
            self?.showAdded = false
        }
        return true
    }
}
