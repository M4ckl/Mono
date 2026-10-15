import Testing
import Foundation
@testable import Mono

struct TrendAnalysisTests {

    private let monthStart = date(2026, 9, 1)

    private func dailyEntries(_ amounts: [Decimal]) -> [SpendingEntry] {
        amounts.enumerated().map { offset, amount in
            let day = calendar.date(byAdding: .day, value: offset, to: monthStart) ?? monthStart
            return SpendingEntry(amount: amount, date: day)
        }
    }

    private func expectEqual(_ result: TrendAnalysis, needs: Decimal, wants: Decimal, extra: Decimal,
                             sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(result == TrendAnalysis(needs: needs, wants: wants, extra: extra), sourceLocation: sourceLocation)
    }

    @Test("One 350 PLN purchase among 50 PLN expenses: the excess over the wants limit goes to extra")
    func singleBigPurchaseAmongRoutineExpenses() {
        let entries = dailyEntries(Array(repeating: 50, count: 29) + [350])

        let result = TrendAnalysis.calculate(entries: entries)

        expectEqual(result, needs: 1510, wants: 90, extra: 200)
    }

    @Test("Mixed small, regular, medium and big expenses are split by median-based limits")
    func mixedExpensesSplitByMedianLimits() {
        let amounts: [Decimal] = Array(repeating: 40, count: 20)
            + Array(repeating: 120, count: 6)
            + Array(repeating: 15, count: 3)
            + [600]
        let entries = dailyEntries(amounts)

        let result = TrendAnalysis.calculate(entries: entries)

        expectEqual(result, needs: 1181, wants: 504, extra: 480)
    }

    @Test("Empty entries produce zero")
    func emptyInputReturnsZero() {
        #expect(TrendAnalysis.calculate(entries: []) == .zero)
    }

    @Test("Floors are the PLN values converted to the block's currency")
    func floorsFollowCurrency() {
        let rates = FixedRateConverter(value: dec("0.23"))
        #expect(TrendAnalysis.Floors.for(.pln, converter: rates) == .pln)
        #expect(TrendAnalysis.Floors.for(.eur, converter: rates) == TrendAnalysis.Floors(needs: dec("6.9"), wants: 23))
        #expect(TrendAnalysis.Floors.for(nil, converter: rates) == .pln)
    }

    @Test("A 20 EUR expense among 5 EUR ones is partly wants, as it would be at PLN scale")
    func euroFloorsSplitSmallAmounts() {
        let entries = dailyEntries([5, 5, 5, 20])
        let floors = TrendAnalysis.Floors(needs: dec("6.9"), wants: 23)

        let result = TrendAnalysis.calculate(entries: entries, floors: floors)

        expectEqual(result, needs: dec("21.9"), wants: dec("13.1"), extra: 0)
        #expect(TrendAnalysis.calculate(entries: entries).needs == 35)
    }
}
