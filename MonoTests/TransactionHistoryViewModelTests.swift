import Testing
import Foundation
import SwiftData
@testable import Mono

@MainActor
struct TransactionHistoryViewModelTests {

    private let container: ModelContainer
    private let block: SpendingBlock
    private let viewModel: TransactionHistoryViewModel

    init() throws {
        container = try makeContainer()
        let context = container.mainContext
        block = SpendingBlock(name: "Food", currency: .pln)
        context.insert(block)
        for (day, amount) in zip(1...7, [10, 20, 70, 40, 50, 30, 60]) {
            context.insert(ExpenseTransaction(amount: Decimal(amount), date: date(2026, 9, day), block: block))
        }
        try context.save()
        viewModel = TransactionHistoryViewModel(
            block: block,
            expenses: SwiftDataExpenseRepository(context: context, converter: FixedRateConverter(value: 1))
        )
    }

    @Test func recentIsTheNewestFiveWhateverTheSort() {
        viewModel.sortOrder = .amount
        #expect(viewModel.recent.map(\.amount) == [60, 30, 50, 40, 70])
    }

    @Test func transactionsFollowTheSortOrder() {
        viewModel.sortOrder = .date
        #expect(viewModel.transactions.map(\.amount) == [60, 30, 50, 40, 70, 20, 10])
        viewModel.sortOrder = .amount
        #expect(viewModel.transactions.map(\.amount) == [70, 60, 50, 40, 30, 20, 10])
    }

    @Test func deleteRemovesTheTransaction() throws {
        let newest = try #require(viewModel.recent.first)
        #expect(viewModel.delete(newest))
        #expect(block.transactions.count == 6)
        #expect(viewModel.errorMessage == nil)
    }

    @Test func failedDeleteKeepsTheTransactionAndShowsAnError() throws {
        let failing = TransactionHistoryViewModel(block: block, expenses: FailingExpenseRepository())
        let newest = try #require(failing.recent.first)

        #expect(!failing.delete(newest))
        #expect(block.transactions.count == 7)
        #expect(failing.errorMessage != nil)
    }
}
