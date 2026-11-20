import Testing
import Foundation
import SwiftData
@testable import Mono

@MainActor
struct TrendsViewModelTests {
    
    private let now = date(2026, 9, 15)
    
    @Test func startsOnCurrentMonth() {
        let viewModel = TrendsViewModel(now: now, calendar: calendar, converter: StaticRatesConverter())
        #expect(viewModel.month == 9)
        #expect(viewModel.year == 2026)
        #expect(viewModel.years == Array(2024...2100))
    }
    
    /// Non-Gregorian calendars used to trap (Buddhist 2100 = 1557 CE, before the lower bound).
    @Test(arguments: [Calendar.Identifier.buddhist, .hebrew, .japanese, .islamicUmmAlQura, .persian])
    func nonGregorianCalendarsUseGregorianMonths(identifier: Calendar.Identifier) {
        var source = Calendar(identifier: identifier)
        source.timeZone = calendar.timeZone
        let viewModel = TrendsViewModel(now: now, calendar: source, converter: StaticRatesConverter())
        #expect(viewModel.month == 9)
        #expect(viewModel.year == 2026)
        #expect(viewModel.years == Array(2024...2100))
        #expect(viewModel.selectableRange.lowerBound < viewModel.selectableRange.upperBound)
    }

    @Test(arguments: [
        (2025, 3, 2025, 3),
        (2020, 1, 2024, 9),
        (2101, 6, 2100, 12)
    ])
    func selectClampsToRange(year: Int, month: Int, expectedYear: Int, expectedMonth: Int) {
        let viewModel = TrendsViewModel(now: now, calendar: calendar, converter: StaticRatesConverter())
        viewModel.select(month: month, year: year)
        #expect(viewModel.year == expectedYear)
        #expect(viewModel.month == expectedMonth)
    }

    @Test func isCurrentMonthTracksSelectionAndSelectCurrentMonthReturns() {
        let viewModel = TrendsViewModel(now: now, calendar: calendar, converter: StaticRatesConverter())
        #expect(viewModel.isCurrentMonth)

        viewModel.select(month: 3, year: 2025)
        #expect(!viewModel.isCurrentMonth)

        viewModel.selectCurrentMonth()
        #expect(viewModel.isCurrentMonth)
        #expect(viewModel.month == 9)
        #expect(viewModel.year == 2026)
    }

    @Test(arguments: [0, 13])
    func monthNameOutOfRangeIsEmpty(month: Int) {
        let viewModel = TrendsViewModel(now: now, calendar: calendar, converter: StaticRatesConverter())
        #expect(viewModel.monthName(month).isEmpty)
        #expect(viewModel.monthName(1) == calendar.standaloneMonthSymbols[0])
    }

    /// The app language comes in as the view's `\.locale`, not the system locale.
    @Test func monthNamesFollowTheAppLanguage() {
        let viewModel = TrendsViewModel(now: now, calendar: calendar, converter: StaticRatesConverter())
        let polish = Locale(identifier: "pl")
        #expect(viewModel.monthName(9, locale: polish) == "wrzesień")
        #expect(date(2026, 9, 15).monthYearString(locale: polish).lowercased().hasPrefix("wrzesień"))
        #expect(date(2026, 9, 15).monthYearString(locale: Locale(identifier: "de")).hasPrefix("September"))
    }

    @Test func summaryAndDaysUseTheInjectedClockAndCalendar() throws {
        let container = try makeContainer()
        let block = SpendingBlock(name: "A", currency: .pln)
        container.mainContext.insert(block)
        container.mainContext.insert(ExpenseTransaction(amount: 12, date: date(2026, 9, 3), block: block))
        container.mainContext.insert(ExpenseTransaction(amount: 99, date: date(2026, 8, 31), block: block))
        let viewModel = TrendsViewModel(now: now, calendar: calendar, converter: StaticRatesConverter())

        let summary = viewModel.summary(for: block)
        let days = viewModel.days(for: block)

        #expect(summary.total == 12)
        #expect(days.first { $0.day == 3 }?.amount == 12)
    }

    
    @Test func togglesBlocksIndependently() {
        let viewModel = TrendsViewModel(now: date(2026, 9, 15), calendar: calendar, converter: StaticRatesConverter())
        let first = UUID(), second = UUID()
        
        #expect(!viewModel.isExpanded(first))
        viewModel.toggleBlock(first)
        viewModel.toggleBlock(second)
        #expect(viewModel.isExpanded(first) && viewModel.isExpanded(second))
        
        viewModel.toggleBlock(first)
        #expect(!viewModel.isExpanded(first) && viewModel.isExpanded(second))
    }

    @Test func followsTheCurrentMonthAcrossARollover() {
        let viewModel = TrendsViewModel(now: now, calendar: calendar, converter: StaticRatesConverter())
        viewModel.refreshToday(date(2026, 10, 1))
        #expect(viewModel.month == 10)
        #expect(viewModel.isCurrentMonth)
    }

    @Test func staysOnAPickedMonthAcrossARollover() {
        let viewModel = TrendsViewModel(now: now, calendar: calendar, converter: StaticRatesConverter())
        viewModel.select(month: 7, year: 2026)
        viewModel.refreshToday(date(2026, 10, 1))
        #expect(viewModel.month == 7)

        viewModel.selectCurrentMonth()
        viewModel.refreshToday(date(2026, 11, 2))
        #expect(viewModel.month == 11)
    }
}
