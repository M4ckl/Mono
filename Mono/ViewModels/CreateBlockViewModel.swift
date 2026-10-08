import Foundation
import Observation

@Observable
final class CreateBlockViewModel {
    var name: String = ""
    var selectedCurrency: Currency = .pln
    
    var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    var isValid: Bool {
        !trimmedName.isEmpty
    }
}
