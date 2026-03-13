import Foundation

struct TrendAnalysis {
    let needs: Int
    let wants: Int
    let extra: Int
    
    static func calculate(transactions: [ExpenseTransaction], daysInPeriod: Int) -> TrendAnalysis {
        guard !transactions.isEmpty, daysInPeriod > 0 else {
            return TrendAnalysis(needs: 0, wants: 0, extra: 0)
        }

        let total = transactions.reduce(0) { $0 + $1.amount }
        guard total > 0 else {
            return TrendAnalysis(needs: 0, wants: 0, extra: 0)
        }

        let uniqueDays = Set(transactions.map { Calendar.current.startOfDay(for: $0.date) }).count
        let frequency = Double(uniqueDays) / Double(daysInPeriod)

        let countDouble = Double(transactions.count)
        let avgAmount = Double(total) / countDouble
        
        let sumOfSquaredAvgDiff = transactions.map { pow(Double($0.amount) - avgAmount, 2.0) }.reduce(0, +)
        let stdDev = sqrt(sumOfSquaredAvgDiff / countDouble)

        let volatility = avgAmount > 0 ? (stdDev / avgAmount) : 0

        let nShare: Double
        let wShare: Double
        let eShare: Double
        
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
