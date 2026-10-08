import Foundation
import Observation

@Observable
final class TrendsViewModel {
    private(set) var currentMonth: Date
    var showMonthPicker = false
    private(set) var expandedBlocks: Set<UUID> = []

    let years: [Int]
    let selectableRange: ClosedRange<Date>
    private let calendar: Calendar
    private static let lastYear = 2100

    init(now: Date = .now, calendar: Calendar = .current) {
        self.calendar = calendar
        let start = calendar.dateInterval(of: .month, for: now)?.start ?? now
        let lower = calendar.date(byAdding: .year, value: -2, to: start) ?? start
        // Planning runs far ahead: the picker goes up to December 2100.
        let upper = calendar.date(from: DateComponents(year: Self.lastYear, month: 12, day: 1)) ?? start

        currentMonth = start
        selectableRange = lower...upper
        years = Array(calendar.component(.year, from: lower)...calendar.component(.year, from: upper))
    }

    var month: Int { calendar.component(.month, from: currentMonth) }
    var year: Int { calendar.component(.year, from: currentMonth) }

    func isExpanded(_ id: UUID) -> Bool {
        expandedBlocks.contains(id)
    }
    
    func toggleBlock(_ id: UUID) {
        if expandedBlocks.remove(id) == nil {
            expandedBlocks.insert(id)
        }
    }
    
    func monthName(_ month: Int) -> String {
        calendar.standaloneMonthSymbols[month - 1]
    }

    func select(month: Int, year: Int) {
        guard let date = calendar.date(from: DateComponents(year: year, month: month, day: 1)) else { return }
        currentMonth = min(max(date, selectableRange.lowerBound), selectableRange.upperBound)
    }
}
