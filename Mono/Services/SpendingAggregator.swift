import Foundation

nonisolated enum SpendingAggregator {
    
    struct MonthSummary: Sendable {
        let entries: [SpendingEntry]
        let total: Double
        let analysis: TrendAnalysis
    }
    
    static func monthSummary(entries: [SpendingEntry], month: Date, calendar: Calendar) -> MonthSummary {
        let monthEntries = filter(entries, toMonthOf: month, calendar: calendar)
        let days = calendar.range(of: .day, in: .month, for: month)?.count ?? 30
        return MonthSummary(
            entries: monthEntries,
            total: monthEntries.reduce(0) { $0 + $1.amount },
            analysis: TrendAnalysis.calculate(entries: monthEntries, daysInPeriod: days)
        )
    }
    
    static func daysOfMonth(entries: [SpendingEntry], month: Date, now: Date, calendar: Calendar) -> [DayPoint] {
        guard let monthStart = calendar.dateInterval(of: .month, for: month)?.start,
              let days = calendar.range(of: .day, in: .month, for: month) else { return [] }
        
        var totals: [Int: Double] = [:]
        for entry in filter(entries, toMonthOf: month, calendar: calendar) {
            totals[calendar.component(.day, from: entry.date), default: 0] += entry.amount
        }
        let today = calendar.startOfDay(for: now)
        
        return days.map { day in
            let date = calendar.date(byAdding: .day, value: day - 1, to: monthStart) ?? monthStart
            return DayPoint(day: day, amount: totals[day] ?? 0, isFuture: date > today)
        }
    }
    
    private static func filter(_ entries: [SpendingEntry], toMonthOf month: Date, calendar: Calendar) -> [SpendingEntry] {
        guard let interval = calendar.dateInterval(of: .month, for: month) else { return [] }
        return entries.filter { $0.date >= interval.start && $0.date < interval.end }
    }
}
