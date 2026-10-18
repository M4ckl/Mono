import Foundation
import Observation
import os

@Observable
final class MonoMainViewModel {
    /// Sanitised on every change (`AmountInput`): digits, one separator, max 2 decimals.
    var amountString: String = "" {
        didSet {
            let cleaned = AmountInput.sanitized(amountString)
            if cleaned != amountString { amountString = cleaned }
        }
    }
    /// Optional, cut to `ExpenseName.maxLength` as it's typed; empty shows the "Expense" placeholder.
    var expenseName: String = "" {
        didSet {
            let limited = ExpenseName.limited(expenseName)
            if limited != expenseName { expenseName = limited }
        }
    }
    var currency: Currency
    /// An ID, not the model: a block deleted elsewhere must not be read before `syncSelection` runs.
    private(set) var selectedBlockID: UUID? = nil
    
    private(set) var showTrends = false
    /// Settable for the navigation binding (system pop); open it with `openBlocks()`.
    var showBlocks = false
    private(set) var showAdded = false
    private(set) var savedCount = 0
    var errorMessage: String?
    /// Bumped by the widget's link; the view handles each bump once (`takeEntryRequest`).
    private(set) var entryRequest = 0
    @ObservationIgnored private var handledEntryRequest = 0
    
    private let blocks: any BlockRepository
    private let expenses: any ExpenseRepository
    private let defaultCurrency: () -> Currency
    private var addedResetTask: Task<Void, Never>?
    @ObservationIgnored private var rankedNames: (key: RankingKey, names: [ExpenseNameSuggestions.Ranked])?

    /// Changes whenever the names can: expenses are only added here (`savedCount`) or deleted (the count).
    /// Editing a name or undoing a delete would need a new key part.
    private struct RankingKey: Equatable {
        let block: UUID
        let expenseCount: Int
        let savedCount: Int
    }
    
    init(blocks: any BlockRepository, expenses: any ExpenseRepository, defaultCurrency: @escaping () -> Currency = { .pln }) {
        self.blocks = blocks
        self.expenses = expenses
        self.defaultCurrency = defaultCurrency
        self.currency = defaultCurrency()
    }
    
    isolated deinit {
        addedResetTask?.cancel()
    }
    
    private var parsedAmount: Decimal? {
        Decimal(string: amountString.replacingOccurrences(of: ",", with: "."), locale: Locale(identifier: "en_US_POSIX"))
    }
    
    func selectedBlock(in blocks: [SpendingBlock]) -> SpendingBlock? {
        blocks.first { $0.id == selectedBlockID }
    }
    
    /// The selected block's most used names starting with `typed`; the ranking is cached, so a keystroke only filters.
    func nameSuggestions(matching typed: String, in blocks: [SpendingBlock]) -> [String] {
        guard let block = selectedBlock(in: blocks), block.isAlive else { return [] }
        let key = RankingKey(block: block.id, expenseCount: block.transactions.count, savedCount: savedCount)
        if rankedNames?.key != key {
            let uses = block.transactions.map { ExpenseNameSuggestions.Use(name: $0.name, date: $0.date) }
            rankedNames = (key, ExpenseNameSuggestions.ranked(uses))
        }
        return ExpenseNameSuggestions.matching(typed, in: rankedNames?.names ?? [])
    }

    func applySuggestion(_ name: String) {
        expenseName = name
    }

    func requestExpenseEntry() {
        entryRequest += 1
    }

    /// `true` once per widget tap, so a view appearing later (after onboarding) doesn't replay it.
    func takeEntryRequest() -> Bool {
        guard entryRequest != handledEntryRequest else { return false }
        handledEntryRequest = entryRequest
        return true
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
        if let code = block?.currencyCode {
            currency = code
        }
    }
    
    /// Trends and Blocks never open on top of each other.
    func openTrends() {
        guard !showBlocks else { return }
        showTrends = true
    }
    
    func closeTrends() {
        showTrends = false
    }
    
    func openBlocks() {
        guard !showTrends else { return }
        showBlocks = true
    }
    
    /// One instance for the inline form, not rebuilt on every render.
    @ObservationIgnored private(set) lazy var createBlockViewModel = CreateBlockViewModel(repository: blocks, defaultCurrency: defaultCurrency)
    
    /// Clears the amount and name but keeps the block and entry currency for the next expense.
    @discardableResult
    func addExpense(in blocks: [SpendingBlock]) -> Bool {
        guard canSave, let amount = parsedAmount, let block = selectedBlock(in: blocks),
              block.isAlive else { return false }
        
        do {
            try expenses.add(amount: amount, in: currency, name: expenseName, to: block, at: .now)
        } catch {
            Logger.persistence.error("Add expense failed: \(error)")
            errorMessage = error.userMessage
            return false
        }
        
        amountString = ""
        expenseName = ""
        savedCount += 1
        
        showAdded = true
        addedResetTask?.cancel()
        addedResetTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(1.5)) } catch { return }
            guard !Task.isCancelled else { return }
            self?.showAdded = false
        }
        return true
    }
}
