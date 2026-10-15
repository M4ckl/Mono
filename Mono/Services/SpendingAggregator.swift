import Foundation

/// Entries are bucketed by the day they were entered in their own time zone (`SpendingEntry.localDay`).
nonisolated enum SpendingAggregator {

    struct MonthSummary: Sendable {
        let entries: [SpendingEntry]
        let total: Decimal
        let analysis: TrendAnalysis
    }

    static func monthSummary(entries: [SpendingEntry], month: Date, calendar: Calendar,
                             floors: TrendAnalysis.Floors = .pln) -> MonthSummary {
        let monthEntries = filter(entries, toMonthOf: month, calendar: calendar)
        return MonthSummary(
            entries: monthEntries,
            total: monthEntries.reduce(0) { $0 + $1.amount },
            analysis: TrendAnalysis.calculate(entries: monthEntries, floors: floors)
        )
    }

    static func daysOfMonth(entries: [SpendingEntry], month: Date, now: Date, calendar: Calendar) -> [DayPoint] {
        guard let monthStart = calendar.dateInterval(of: .month, for: month)?.start,
              let days = calendar.range(of: .day, in: .month, for: month) else { return [] }

        var totals: [Int: Decimal] = [:]
        for entry in filter(entries, toMonthOf: month, calendar: calendar) {
            guard let day = entry.localDay(in: calendar).day else { continue }
            totals[day, default: 0] += entry.amount
        }
        let today = calendar.startOfDay(for: now)

        return days.map { day in
            let date = calendar.date(byAdding: .day, value: day - 1, to: monthStart) ?? monthStart
            return DayPoint(day: day, date: date, amount: totals[day] ?? 0, isFuture: date > today)
        }
    }

    private static func filter(_ entries: [SpendingEntry], toMonthOf month: Date, calendar: Calendar) -> [SpendingEntry] {
        let target = calendar.dateComponents([.year, .month], from: month)
        return entries.filter { $0.isOnDay(target, calendar: calendar) }
    }
}
