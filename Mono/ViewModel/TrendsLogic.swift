import Foundation

// MARK: - Date Extensions для работы с неделями
extension Date {
    var startOfMonth: Date {
        Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: self))!
    }
    
    var endOfMonth: Date {
        Calendar.current.date(byAdding: DateComponents(month: 1, day: -1), to: self.startOfMonth)!
    }
    
    // Получить номер недели внутри месяца (1-5)
    func weekOfMonth(calendar: Calendar = .current) -> Int {
        return calendar.component(.weekOfMonth, from: self)
    }
    
    func monthYearString() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        return formatter.string(from: self)
    }
}

// MARK: - Логика расчета формул
struct TrendAnalysis {
    let needs: Int
    let wants: Int
    let extra: Int
    
    static func calculate(transactions: [ExpenseTransaction], daysInPeriod: Int) -> TrendAnalysis {
        let total = transactions.reduce(0) { $0 + $1.amount }
        guard total > 0, daysInPeriod > 0 else {
            return TrendAnalysis(needs: 0, wants: 0, extra: 0)
        }
        
        // 1. Частота (Frequency)
        let uniqueDays = Set(transactions.map { Calendar.current.startOfDay(for: $0.date) }).count
        let frequency = Double(uniqueDays) / Double(daysInPeriod)
        
        // 2. Стабильность (Volatility)
        let avgAmount = Double(total) / Double(transactions.count)
        let amounts = transactions.map { Double($0.amount) }
        let sumOfSquaredAvgDiff = amounts.map { pow($0 - avgAmount, 2.0) }.reduce(0, +)
        let stdDev = sqrt(sumOfSquaredAvgDiff / Double(amounts.count))
        let volatility = stdDev / avgAmount
        
        // 3. Распределение
        var nShare = 0.0
        var wShare = 0.0
        var eShare = 0.0
        
        if frequency >= 0.5 && volatility <= 0.4 {
            // Need (Часто и стабильно)
            nShare = 0.8; wShare = 0.2; eShare = 0.0
        } else if frequency >= 0.2 {
            // Want (Средне)
            nShare = 0.3; wShare = 0.5; eShare = 0.2
        } else {
            // Extra (Редко или нестабильно)
            nShare = 0.1; wShare = 0.2; eShare = 0.7
        }
        
        return TrendAnalysis(
            needs: Int(Double(total) * nShare),
            wants: Int(Double(total) * wShare),
            extra: Int(Double(total) * eShare)
        )
    }
}
