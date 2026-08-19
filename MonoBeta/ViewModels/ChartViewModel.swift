import SwiftUI

@Observable
final class ChartViewModel {
    var selectedWeek: Int? = nil
    
    func selectWeek(_ week: Int?) {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            selectedWeek = week
        }
    }
    
    func getWeeklyData(from transactions: [ExpenseTransaction], for month: Date) -> [WeekData] {
        let calendar = Calendar.current
        var data: [WeekData] = []
        guard let range = calendar.range(of: .weekOfMonth, in: .month, for: month) else { return [] }
        
        for week in 1...range.count {
            let weekTx = transactions.filter { calendar.component(.weekOfMonth, from: $0.date) == week }
            let total = weekTx.reduce(0.0) { $0 + $1.amount }
            
            var isFuture = false
            if month.startOfMonth > Date() {
                isFuture = true
            } else if month.startOfMonth < Date().startOfMonth {
                isFuture = false
            } else {
                let currentWeek = calendar.component(.weekOfMonth, from: Date())
                isFuture = week > currentWeek
            }
            
            data.append(WeekData(weekNumber: week, amount: total, isFuture: isFuture))
        }
        return data
    }
    
    func getDailyData(from transactions: [ExpenseTransaction], for month: Date, weekNumber: Int) -> [DayData] {
        let calendar = Calendar.current
        let startOfMonth = month.startOfMonth
        let endOfMonth = month.endOfMonth
        
        var targetDateInWeek: Date? = nil
        var d = startOfMonth
        while d <= endOfMonth {
            if calendar.component(.weekOfMonth, from: d) == weekNumber {
                targetDateInWeek = d
                break
            }
            d = calendar.date(byAdding: .day, value: 1, to: d)!
        }
        
        guard let target = targetDateInWeek else { return [] }
        let weekStart = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: target))!
        
        var data: [DayData] = []
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.dateFormat = "EEE"
        
        for i in 0..<7 {
            let dayDate = calendar.date(byAdding: .day, value: i, to: weekStart)!
            let isFuture = calendar.startOfDay(for: dayDate) > calendar.startOfDay(for: Date())
            let dayTx = transactions.filter { calendar.isDate($0.date, inSameDayAs: dayDate) }
            let total = dayTx.reduce(0.0) { $0 + $1.amount }
            let name = formatter.string(from: dayDate).uppercased()
            data.append(DayData(weekdayName: name, date: dayDate, amount: total, isFuture: isFuture))
        }
        return data
    }
}
