import Foundation
import Observation
import os

@Observable
final class EditBlockViewModel: Identifiable {
    let block: SpendingBlock
    /// Cut to `BlockName.maxLength` as it's typed.
    var newName: String {
        didSet {
            let limited = BlockName.limited(newName)
            if limited != newName { newName = limited }
        }
    }
    /// Picking another currency pre-fills the default rate.
    var newCurrency: Currency {
        didSet { updateExchangeRate() }
    }
    /// Keeps digits and a single separator, so "1.2.3" can't parse as 1.2 and rewrite the history.
    var exchangeRateString: String = "1.00" {
        didSet {
            let cleaned = AmountInput.sanitized(exchangeRateString, maxIntegerDigits: 4, maxFractionDigits: ExchangeRates.maxFractionDigits)
            if cleaned != exchangeRateString { exchangeRateString = cleaned }
        }
    }
    var showHistory = false
    var errorMessage: String?
    /// The latest transactions here and the full list on the History screen.
    let history: TransactionHistoryViewModel
    
    private let repository: any BlockRepository
    private let converter: any CurrencyConverter
    
    init(block: SpendingBlock, repository: any BlockRepository, expenses: any ExpenseRepository, converter: any CurrencyConverter) {
        self.block = block
        self.repository = repository
        self.converter = converter
        history = TransactionHistoryViewModel(block: block, expenses: expenses)
        newName = BlockName.limited(block.name)
        let currency = block.currencyCode
        newCurrency = currency ?? .pln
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
    
    /// Compared in normalized form, so a name stored before the length limit doesn't count as edited.
    private var storedName: String {
        BlockName.normalized(block.name) ?? block.name
    }

    var hasChanges: Bool {
        (BlockName.normalized(newName) ?? "") != storedName || isCurrencyChanged
    }

    var isValid: Bool {
        BlockName.normalized(newName) != nil && (!isCurrencyChanged || parsedRate != nil)
    }
    
    private func updateExchangeRate() {
        guard isCurrencyChanged, let current = block.currencyCode else { return }
        let rate = converter.rate(from: current, to: newCurrency)
        exchangeRateString = rate.formatted(
            .number.precision(.fractionLength(2...ExchangeRates.maxFractionDigits)).grouping(.never).locale(Locale(identifier: "en_US_POSIX"))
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
            if let name = BlockName.normalized(newName), name != storedName {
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
