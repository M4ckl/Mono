import Testing
import Foundation
@testable import Mono

@MainActor
struct TrendsViewModelTests {
    
    private let now = date(2026, 9, 15)
    
    @Test func startsOnCurrentMonth() {
        let viewModel = TrendsViewModel(now: now, calendar: calendar)
        #expect(viewModel.month == 9)
        #expect(viewModel.year == 2026)
        #expect(viewModel.years == Array(2024...2100))
    }
    
    @Test(arguments: [
        (2025, 3, 2025, 3),   // inside the range
        (2020, 1, 2024, 9),   // before the range → clamped to its start
        (2101, 6, 2100, 12)   // after the range → clamped to its end (December 2100)
    ])
    func selectClampsToRange(year: Int, month: Int, expectedYear: Int, expectedMonth: Int) {
        let viewModel = TrendsViewModel(now: now, calendar: calendar)
        viewModel.select(month: month, year: year)
        #expect(viewModel.year == expectedYear)
        #expect(viewModel.month == expectedMonth)
    }
}
