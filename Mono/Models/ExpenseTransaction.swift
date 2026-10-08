import Foundation
import SwiftData

@Model
final class ExpenseTransaction {
    var id: UUID
    var amount: Double
    var date: Date
    
    var block: SpendingBlock?
    
    init(amount: Double, date: Date = Date(), block: SpendingBlock? = nil) {
        self.id = UUID()
        self.amount = amount
        self.date = date
        self.block = block
    }
    
    var entry: SpendingEntry {
        SpendingEntry(amount: amount, date: date)
    }
}
