import Testing
import Foundation
@testable import Mono

@MainActor
struct TransactionSortingTests {
    
    private let transactions = [
        ExpenseTransaction(amount: 20, date: date(2026, 9, 1)),
        ExpenseTransaction(amount: 50, date: date(2026, 9, 2)),
        ExpenseTransaction(amount: 20, date: date(2026, 9, 3))
    ]
    
    @Test func dateSortsNewestFirst() {
        let sorted = TransactionSorting.sorted(transactions, by: .date)
        #expect(sorted.map(\.date) == [date(2026, 9, 3), date(2026, 9, 2), date(2026, 9, 1)])
    }
    
    @Test func amountSortsLargestFirstThenNewest() {
        let sorted = TransactionSorting.sorted(transactions, by: .amount)
        #expect(sorted.map(\.amount) == [50, 20, 20])
        #expect(sorted[1].date == date(2026, 9, 3))
    }

    @Test func fullTiesHaveAStableOrder() {
        let twins = [
            ExpenseTransaction(amount: 10, date: date(2026, 9, 1)),
            ExpenseTransaction(amount: 10, date: date(2026, 9, 1))
        ]
        let first = TransactionSorting.sorted(twins, by: .date).map(\.id)
        let reversed = TransactionSorting.sorted(twins.reversed(), by: .date).map(\.id)
        #expect(first == reversed)
    }
}
