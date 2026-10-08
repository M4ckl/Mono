import Foundation
import Observation
import os

@Observable
final class EditBlockViewModel {
    let block: SpendingBlock
    var newName: String
    var newCurrency: Currency
    var exchangeRateString: String = "1.00"
    var showHistory = false
    
    private let repository: any BlockRepository
    private let expenses: any ExpenseRepository
    private let converter: any CurrencyConverter
    
    static let recentLimit = 5
    
    init(block: SpendingBlock, repository: any BlockRepository, expenses: any ExpenseRepository, converter: any CurrencyConverter) {
        self.block = block
        self.repository = repository
        self.expenses = expenses
        self.converter = converter
        self.newName = block.name
        self.newCurrency = block.currencyCode
    }
    
    var isCurrencyChanged: Bool {
        newCurrency != block.currencyCode
    }
    
    private var trimmedName: String {
        newName.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    var parsedRate: Decimal? {
        let normalized = exchangeRateString.replacingOccurrences(of: ",", with: ".")
        guard let rate = Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX")), rate > 0 else { return nil }
        return rate
    }
    
    var hasChanges: Bool {
        trimmedName != block.name || isCurrencyChanged
    }

    var isValid: Bool {
        !trimmedName.isEmpty && (!isCurrencyChanged || parsedRate != nil)
    }
    
    func updateExchangeRate() {
        guard isCurrencyChanged else { return }
        let rate = converter.rate(from: block.currencyCode, to: newCurrency)
        exchangeRateString = rate.formatted(
            .number.precision(.fractionLength(2)).grouping(.never).locale(Locale(identifier: "en_US_POSIX"))
        )
    }
    
    var recentTransactions: [ExpenseTransaction] {
        Array(TransactionSorting.sorted(block.transactions, by: .date).prefix(Self.recentLimit))
    }
    
    @discardableResult
    func deleteTransaction(_ transaction: ExpenseTransaction) -> Bool {
        do {
            try expenses.delete(transaction)
            return true
        } catch {
            Logger.persistence.error("Delete transaction failed: \(error)")
            return false
        }
    }
    
    func makeHistoryViewModel() -> TransactionHistoryViewModel {
        TransactionHistoryViewModel(block: block, expenses: expenses)
    }
    
    @discardableResult
    func saveChanges() -> Bool {
        guard isValid else { return false }
        do {
            if trimmedName != block.name {
                try repository.rename(block, to: trimmedName)
            }
            if isCurrencyChanged, let rate = parsedRate {
                try repository.changeCurrency(block, to: newCurrency, rate: rate)
            }
            return true
        } catch {
            Logger.persistence.error("Save block changes failed: \(error)")
            return false
        }
    }
}
