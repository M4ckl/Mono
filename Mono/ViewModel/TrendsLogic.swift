import Foundation

extension Date {
    var startOfMonth: Date {
        Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: self))!
    }
    
    var endOfMonth: Date {
        Calendar.current.date(byAdding: DateComponents(month: 1, day: -1), to: self.startOfMonth)!
    }

    func weekOfMonth(calendar: Calendar = .current) -> Int {
        return calendar.component(.weekOfMonth, from: self)
    }
    
    func monthYearString() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        return formatter.string(from: self)
    }
}

struct TrendAnalysis {
    let needs: Int
    let wants: Int
    let extra: Int
    
    static func calculate(transactions: [ExpenseTransaction], daysInPeriod: Int) -> TrendAnalysis {
        let total = transactions.reduce(0) { $0 + $1.amount }
        guard total > 0, daysInPeriod > 0 else {
            return TrendAnalysis(needs: 0, wants: 0, extra: 0)
        }

        let uniqueDays = Set(transactions.map { Calendar.current.startOfDay(for: $0.date) }).count
        let frequency = Double(uniqueDays) / Double(daysInPeriod)

        let avgAmount = Double(total) / Double(transactions.count)
        let amounts = transactions.map { Double($0.amount) }
        let sumOfSquaredAvgDiff = amounts.map { pow($0 - avgAmount, 2.0) }.reduce(0, +)
        let stdDev = sqrt(sumOfSquaredAvgDiff / Double(amounts.count))
        let volatility = stdDev / avgAmount

        var nShare = 0.0
        var wShare = 0.0
        var eShare = 0.0
        
        if frequency >= 0.5 && volatility <= 0.4 {
            nShare = 0.8; wShare = 0.2; eShare = 0.0
        } else if frequency >= 0.2 {
            nShare = 0.3; wShare = 0.5; eShare = 0.2
        } else {
            nShare = 0.1; wShare = 0.2; eShare = 0.7
        }
        
        return TrendAnalysis(
            needs: Int(Double(total) * nShare),
            wants: Int(Double(total) * wShare),
            extra: Int(Double(total) * eShare)
        )
    }
}
