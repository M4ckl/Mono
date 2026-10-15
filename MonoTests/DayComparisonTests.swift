import Testing
import Foundation
@testable import Mono

struct DayComparisonTests {

    @Test(arguments: [(Decimal(5), Decimal(10), DayComparison.less), (10, 5, .more), (7, 7, .same), (0, 0, .same)])
    func comparesTodayWithYesterday(today: Decimal, yesterday: Decimal, expected: DayComparison) {
        #expect(DayComparison(today: today, yesterday: yesterday) == expected)
    }
}
