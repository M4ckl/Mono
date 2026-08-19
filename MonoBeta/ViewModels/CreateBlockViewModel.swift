import SwiftUI

@Observable
final class CreateBlockViewModel {
    var name: String = ""
    var selectedCurrency: String = "USD"
    let currencies = ["USD", "EUR", "PLN"]
    
    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    func createBlock() -> SpendingBlock? {
        guard isValid else { return nil }
        return SpendingBlock(name: name, currency: selectedCurrency)
    }
}
