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
    /// "Today" for the chart's future days. Rebuilt each time Trends opens, refreshed by `refreshToday`.
    private var now: Date
    /// Converts the analysis floors to each block's currency.
    private let converter: any CurrencyConverter
    private static let lastYear = 2100
    /// Body re-runs (expanding a card, the month sheet) reuse these instead of re-aggregating every block.
    @ObservationIgnored private var summaries: [CacheKey: SpendingAggregator.MonthSummary] = [:]
    @ObservationIgnored private var dayPoints: [CacheKey: [DayPoint]] = [:]

    /// Expenses are only added or deleted, and a currency change rewrites every amount,
    /// so the count and the currency are enough to notice a change.
    private struct CacheKey: Hashable {
        let block: UUID
        let month: Date
        let count: Int
        let currency: String

        init(_ block: SpendingBlock, month: Date) {
            self.block = block.id
            self.month = month
            self.count = block.transactions.count
            self.currency = block.currency
        }
    }

    init(now: Date = .now, calendar: Calendar = .current, converter: any CurrencyConverter) {
        let calendar = Self.gregorian(matching: calendar)
        self.calendar = calendar
        self.now = now
        self.converter = converter
        let start = calendar.dateInterval(of: .month, for: now)?.start ?? now
        let lower = calendar.date(byAdding: .year, value: -2, to: start) ?? start
        let upper = calendar.date(from: DateComponents(year: Self.lastYear, month: 12, day: 1)) ?? start

        currentMonth = start
        selectableRange = lower...upper
        years = Array(calendar.component(.year, from: lower)...calendar.component(.year, from: upper))
    }

    /// Months and the 2100 limit are Gregorian; other calendars (e.g. Buddhist, where 2100 is 1557 CE)
    /// would put the upper bound before the lower one and trap. Keeps the user's zone and week rules.
    private static func gregorian(matching source: Calendar) -> Calendar {
        guard source.identifier != .gregorian else { return source }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = source.timeZone
        calendar.locale = source.locale
        calendar.firstWeekday = source.firstWeekday
        calendar.minimumDaysInFirstWeek = source.minimumDaysInFirstWeek
        return calendar
    }

    var month: Int { calendar.component(.month, from: currentMonth) }
    var year: Int { calendar.component(.year, from: currentMonth) }

    func isExpanded(_ id: UUID) -> Bool {
        expandedBlocks.contains(id)
    }
    
    /// Trends opens with every card collapsed.
    func collapseAll() {
        expandedBlocks.removeAll()
    }

    func toggleBlock(_ id: UUID) {
        if expandedBlocks.remove(id) == nil {
            expandedBlocks.insert(id)
        }
    }
    
    /// In `locale` (the view's `\.locale`, i.e. the app language), not the calendar's system locale.
    func monthName(_ month: Int, locale: Locale? = nil) -> String {
        var calendar = calendar
        if let locale { calendar.locale = locale }
        let symbols = calendar.standaloneMonthSymbols
        return symbols.indices.contains(month - 1) ? symbols[month - 1] : ""
    }
    
    func openMonthPicker() {
        showMonthPicker = true
    }
    
    /// The selected month's total and analysis for `block`, with floors in the block's currency.
    func summary(for block: SpendingBlock) -> SpendingAggregator.MonthSummary {
        let key = CacheKey(block, month: currentMonth)
        if let cached = summaries[key] { return cached }
        let summary = SpendingAggregator.monthSummary(
            entries: block.transactions.map(\.entry),
            month: currentMonth,
            calendar: calendar,
            floors: .for(block.currencyCode, converter: converter)
        )
        summaries[key] = summary
        return summary
    }
    
    func days(for block: SpendingBlock) -> [DayPoint] {
        // Read before the cache, so the view depends on `now` and redraws when `refreshToday` moves it.
        let now = now
        let key = CacheKey(block, month: currentMonth)
        if let cached = dayPoints[key] { return cached }
        let days = SpendingAggregator.daysOfMonth(entries: summary(for: block).entries, month: currentMonth, now: now, calendar: calendar)
        dayPoints[key] = days
        return days
    }

    /// Called at midnight, on becoming active and whenever Trends reopens (the model outlives one visit), so it
    /// doesn't keep yesterday's "today" or summaries cached before expenses were added and deleted elsewhere
    /// (the cache key is only the count, which a delete + add leaves unchanged).
    func refreshToday(_ date: Date = .now) {
        now = date
        summaries.removeAll()
        dayPoints.removeAll()
    }

    /// `true` while the selected month is the one containing `now`; the back-to-today button hides then.
    var isCurrentMonth: Bool {
        calendar.isDate(currentMonth, equalTo: now, toGranularity: .month)
    }

    func selectCurrentMonth() {
        select(month: calendar.component(.month, from: now), year: calendar.component(.year, from: now))
    }

    func select(month: Int, year: Int) {
        guard let date = calendar.date(from: DateComponents(year: year, month: month, day: 1)) else { return }
        currentMonth = min(max(date, selectableRange.lowerBound), selectableRange.upperBound)
        summaries.removeAll()
        dayPoints.removeAll()
    }
}
