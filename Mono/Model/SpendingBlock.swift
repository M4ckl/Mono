import Foundation
import SwiftData

@Model
final class SpendingBlock {
    @Attribute(.unique) var id: UUID
    var name: String
    var currency: String
    
    // Relationship: One block has many transactions
    // .cascade means if we delete the block, all its history is deleted too
    @Relationship(deleteRule: .cascade, inverse: \ExpenseTransaction.block)
    var transactions: [ExpenseTransaction] = []
    
    init(name: String, currency: String) {
        self.id = UUID()
        self.name = name
        self.currency = currency
    }
    
    // Helper to get total for TODAY only
    var todayAmount: Int {
        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: Date())
        
        return transactions
            .filter { $0.date >= todayStart }
            .reduce(0) { $0 + $1.amount }
    }
}

@Model
final class ExpenseTransaction {
    var id: UUID
    var amount: Int
    var date: Date
    var block: SpendingBlock?
    
    init(amount: Int, date: Date = Date()) {
        self.id = UUID()
        self.amount = amount
        self.date = date
    }
}
