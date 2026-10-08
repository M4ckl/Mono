import Testing
import Foundation
@testable import Mono

struct TrendAnalysisTests {

    private let monthStart = date(2026, 9, 1)

    /// One entry per day, starting on `monthStart`, one per amount in order.
    private func dailyEntries(_ amounts: [Double]) -> [SpendingEntry] {
        amounts.enumerated().map { offset, amount in
            let day = calendar.date(byAdding: .day, value: offset, to: monthStart) ?? monthStart
            return SpendingEntry(amount: amount, date: day)
        }
    }

    private func expectEqual(_ result: TrendAnalysis, needs: Double, wants: Double, extra: Double,
                             sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(abs(result.needs - needs) < 0.001, "needs was \(result.needs)", sourceLocation: sourceLocation)
        #expect(abs(result.wants - wants) < 0.001, "wants was \(result.wants)", sourceLocation: sourceLocation)
        #expect(abs(result.extra - extra) < 0.001, "extra was \(result.extra)", sourceLocation: sourceLocation)
    }

    @Test("One 350 PLN purchase among 50 PLN expenses: the excess over the wants limit goes to extra")
    func singleBigPurchaseAmongRoutineExpenses() {
        // Given: median 50 -> needsLimit 60, wantsLimit 150
        let entries = dailyEntries(Array(repeating: 50, count: 29) + [350])

        // When
        let result = TrendAnalysis.calculate(entries: entries, daysInPeriod: 30)

        // Then: needs 29*50 + 60, wants 150-60, extra 350-150
        expectEqual(result, needs: 1510, wants: 90, extra: 200)
    }

    @Test("Mixed small, regular, medium and big expenses are split by median-based limits")
    func mixedExpensesSplitByMedianLimits() {
        // Given: median 40 -> needsLimit 48, wantsLimit 120 (floor 100 is lower)
        let amounts = Array(repeating: 40.0, count: 20)
            + Array(repeating: 120.0, count: 6)
            + Array(repeating: 15.0, count: 3)
            + [600]
        let entries = dailyEntries(amounts)

        // When
        let result = TrendAnalysis.calculate(entries: entries, daysInPeriod: 30)

        // Then
        expectEqual(result, needs: 1181, wants: 504, extra: 480)
    }

    @Test("Empty entries or a zero-day period produce zero")
    func emptyInputReturnsZero() {
        // Given
        let single = dailyEntries([10])

        // When / Then
        #expect(TrendAnalysis.calculate(entries: [], daysInPeriod: 30) == .zero)
        #expect(TrendAnalysis.calculate(entries: single, daysInPeriod: 0) == .zero)
    }
}
