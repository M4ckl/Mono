import Foundation
import SwiftData

@Model
final class SpendingBlock {
    var id: UUID
    var name: String
    var currency: String
    var order: Int
    
    @Relationship(deleteRule: .cascade, inverse: \ExpenseTransaction.block)
    var transactions: [ExpenseTransaction] = []
    
    init(name: String, currency: String, order: Int = 0) {
        self.id = UUID()
        self.name = name
        self.currency = currency
        self.order = order
    }
    
    var todayAmount: Double {
        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: Date())
        
        return transactions
            .filter { $0.date >= todayStart }
            .reduce(0) { $0 + $1.amount }
    }
}
