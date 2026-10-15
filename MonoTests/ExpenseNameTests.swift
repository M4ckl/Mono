import Testing
import Foundation
import SwiftData
@testable import Mono

@MainActor
struct ExpenseNameTests {

    @Test func limitsToMaxLength() {
        let long = String(repeating: "a", count: 40)
        #expect(ExpenseName.limited(long).count == ExpenseName.maxLength)
        #expect(ExpenseName.limited("Coffee") == "Coffee")
    }

    @Test(arguments: [("  Coffee  ", "Coffee"), ("", nil), ("   ", nil)] as [(String, String?)])
    func normalizesToTrimmedOrNil(input: String, expected: String?) {
        #expect(ExpenseName.normalized(input) == expected)
    }

    @Test func repositoryStoresTheNormalizedName() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let block = SpendingBlock(name: "Food", currency: .pln)
        context.insert(block)
        let repository = SwiftDataExpenseRepository(context: context, converter: FixedRateConverter(value: 1))

        try repository.add(amount: 5, in: .pln, name: " Lunch ", to: block, at: .now)
        try repository.add(amount: 6, in: .pln, name: "  ", to: block, at: .now)

        #expect(Set(block.transactions.map(\.name)) == ["Lunch", nil])
    }

    @Test func viewModelLimitsTypingAndClearsAfterAdding() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let blocks = SwiftDataBlockRepository(context: context)
        let food = try blocks.create(name: "Food", currency: .pln)
        let viewModel = MonoMainViewModel(
            blocks: blocks,
            expenses: SwiftDataExpenseRepository(context: context, converter: FixedRateConverter(value: 1))
        )
        viewModel.syncSelection([food])

        viewModel.expenseName = String(repeating: "b", count: 30)
        #expect(viewModel.expenseName.count == ExpenseName.maxLength)

        viewModel.amountString = "3"
        #expect(viewModel.addExpense(in: [food]))
        #expect(food.transactions.first?.name == String(repeating: "b", count: ExpenseName.maxLength))
        #expect(viewModel.expenseName.isEmpty)
    }
}
