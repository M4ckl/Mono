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
    /// The user's main currencies (Settings); the entry currency is always one of them.
    private let mainCurrencies: () -> [Currency]
    private var addedResetTask: Task<Void, Never>?
    
    init(
        blocks: any BlockRepository,
        expenses: any ExpenseRepository,
        defaultCurrency: @escaping () -> Currency = { .pln },
        mainCurrencies: @escaping () -> [Currency] = { MainCurrencies.defaults }
    ) {
        self.blocks = blocks
        self.expenses = expenses
        self.defaultCurrency = defaultCurrency
        self.mainCurrencies = mainCurrencies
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
            currency = mainCurrencies().contains(code) ? code : defaultCurrency()
        }
    }

    /// After the main currencies change, a currency the user removed stops being the entry currency, and the
    /// inline create form follows a new default.
    func syncCurrency() {
        createBlockViewModel.syncDefaultCurrency()
        guard !mainCurrencies().contains(currency) else { return }
        currency = defaultCurrency()
    }
    
    /// Trends and Blocks never open on top of each other.
    func openTrends() {
        guard !showBlocks else { return }
        showTrends = true
    }
    
    func closeTrends() {
        showTrends = false
    }
    
    /// Blocks and Trends are panes of their own in two-pane mode, so the overlay and push are cleared.
    func enterTwoPane() {
        showTrends = false
        showBlocks = false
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
