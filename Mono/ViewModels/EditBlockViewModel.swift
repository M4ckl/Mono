import Foundation
import Observation
import os

@Observable
final class EditBlockViewModel: Identifiable {
    let block: SpendingBlock
    var newName: String
    /// Picking another currency pre-fills the default rate.
    var newCurrency: Currency {
        didSet { updateExchangeRate() }
    }
    /// Keeps digits and a single separator, so "1.2.3" can't parse as 1.2 and rewrite the history.
    var exchangeRateString: String = "1.00" {
        didSet {
            let cleaned = AmountInput.sanitized(exchangeRateString, maxIntegerDigits: 4, maxFractionDigits: 4)
            if cleaned != exchangeRateString { exchangeRateString = cleaned }
        }
    }
    var showHistory = false
    /// A failed save, shown in an alert; cleared when the alert closes.
    var errorMessage: String?
    /// The latest transactions here and the full list on the History screen.
    let history: TransactionHistoryViewModel
    
    private let repository: any BlockRepository
    private let converter: any CurrencyConverter
    
    init(block: SpendingBlock, repository: any BlockRepository, expenses: any ExpenseRepository, converter: any CurrencyConverter) {
        self.block = block
        self.repository = repository
        self.converter = converter
        self.history = TransactionHistoryViewModel(block: block, expenses: expenses)
        self.newName = block.name
        let currency = block.currencyCode
        self.newCurrency = currency ?? .pln
        if currency == nil { exchangeRateString = "" }
    }
    
    /// The stored code as text, also when it isn't a known `Currency`, so the ratio card can name it.
    var currentCurrencyLabel: String {
        block.currency
    }
    
    var isCurrencyChanged: Bool {
        newCurrency != block.currencyCode
    }
    
    var parsedRate: Decimal? {
        let normalized = exchangeRateString.replacingOccurrences(of: ",", with: ".")
        guard let rate = Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX")),
              ExchangeRate.allowed.contains(rate) else { return nil }
        return rate
    }
    
    var hasChanges: Bool {
        (BlockName.normalized(newName) ?? "") != block.name || isCurrencyChanged
    }

    var isValid: Bool {
        BlockName.normalized(newName) != nil && (!isCurrencyChanged || parsedRate != nil)
    }
    
    private func updateExchangeRate() {
        guard isCurrencyChanged, let current = block.currencyCode else { return }
        let rate = converter.rate(from: current, to: newCurrency)
        exchangeRateString = rate.formatted(
            .number.precision(.fractionLength(2...4)).grouping(.never).locale(Locale(identifier: "en_US_POSIX"))
        )
    }
    
    func openHistory() {
        showHistory = true
    }
    
    /// Changes the currency before renaming: it's the write that can be refused.
    @discardableResult
    func saveChanges() -> Bool {
        guard isValid else { return false }
        do {
            if isCurrencyChanged, let rate = parsedRate {
                try repository.changeCurrency(block, to: newCurrency, rate: rate)
            }
            if let name = BlockName.normalized(newName), name != block.name {
                try repository.rename(block, to: name)
            }
            return true
        } catch {
            Logger.persistence.error("Save block changes failed: \(error)")
            errorMessage = error.userMessage
            return false
        }
    }
}
