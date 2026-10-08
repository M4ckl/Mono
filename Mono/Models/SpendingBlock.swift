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
    
    init(name: String, currency: Currency, order: Int = 0) {
        self.id = UUID()
        self.name = name
        self.currency = currency.rawValue
        self.order = order
    }
    
    var currencyCode: Currency {
        get { Currency(rawValue: currency) ?? .usd }
        set { currency = newValue.rawValue }
    }
    
    var todayAmount: Double {
        total(onDayOf: .now)
    }
    
    var yesterdayAmount: Double {
        guard let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: .now) else { return 0 }
        return total(onDayOf: yesterday)
    }
    
    func total(onDayOf day: Date, calendar: Calendar = .current) -> Double {
        guard let interval = calendar.dateInterval(of: .day, for: day) else { return 0 }
        return transactions
            .filter { $0.date >= interval.start && $0.date < interval.end }
            .reduce(0) { $0 + $1.amount }
    }
}
