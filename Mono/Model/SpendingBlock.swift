import Foundation
import SwiftData

@Model
final class SpendingBlock {
    @Attribute(.unique) var id: UUID
    var name: String
    var currency: String
    var amount: Int
    
    init(name: String, currency: String, amount: Int = 0) {
        self.id = UUID()
        self.name = name
        self.currency = currency
        self.amount = amount
    }
}
