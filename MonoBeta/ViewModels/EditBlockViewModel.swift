import SwiftUI
import SwiftData

@Observable
final class EditBlockViewModel {
    var block: SpendingBlock
    var newName: String
    var newCurrency: Currency
    var exchangeRateString: String = "1.0"
    
    init(block: SpendingBlock) {
        self.block = block
        self.newName = block.name
        self.newCurrency = Currency(rawValue: block.currency) ?? .usd
    }
    
    var isCurrencyChanged: Bool {
        newCurrency.rawValue != block.currency
    }
    
    var isValid: Bool {
        !newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    func updateExchangeRate() {
        if isCurrencyChanged {
            if let oldCurr = Currency(rawValue: block.currency) {
                let defaultRate = oldCurr.defaultRate(to: newCurrency)
                exchangeRateString = String(format: "%.2f", defaultRate)
            }
        }
    }
    
    func saveChanges() {
        guard isValid else { return }
        
        block.name = newName
        
        if isCurrencyChanged {
            let safeRateString = exchangeRateString.replacingOccurrences(of: ",", with: ".")
            
            if let rate = Double(safeRateString), rate > 0 {
                for transaction in block.transactions {
                    transaction.amount = transaction.amount * rate
                }
                block.currency = newCurrency.rawValue
            }
        }
    }
}
