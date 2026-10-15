import Testing
import Foundation
import SwiftData
@testable import Mono

@MainActor
struct SaveFailureTests {

    @Test func failedReorderRestoresTheList() throws {
        let container = try makeContainer()
        let blocks = ["A", "B", "C"].map { SpendingBlock(name: $0, currency: .pln) }
        blocks.forEach(container.mainContext.insert)
        let viewModel = BlocksViewModel(
            repository: FailingBlockRepository(),
            expenses: FailingExpenseRepository(),
            converter: StaticRatesConverter()
        )
        viewModel.syncBlocks(blocks)

        viewModel.beginDrag(blocks[0])
        viewModel.updateDrag(toIndex: 2)
        viewModel.endDrag()

        #expect(viewModel.localBlocks.map(\.name) == ["A", "B", "C"])
        #expect(viewModel.errorMessage != nil)
    }

    @Test func failedCreateKeepsTheFormOpen() {
        let viewModel = CreateBlockViewModel(repository: FailingBlockRepository())
        viewModel.name = "A"

        #expect(!viewModel.create())
        #expect(viewModel.errorMessage != nil)
    }

    @Test func failedAddShowsErrorNotAdded() throws {
        let container = try makeContainer()
        let block = SpendingBlock(name: "A", currency: .pln)
        container.mainContext.insert(block)
        let viewModel = MonoMainViewModel(blocks: FailingBlockRepository(), expenses: FailingExpenseRepository())
        viewModel.syncSelection([block])
        viewModel.amountString = "10"

        #expect(!viewModel.addExpense(in: [block]))
        #expect(!viewModel.showAdded)
        #expect(viewModel.amountString == "10")
        #expect(viewModel.errorMessage != nil)
    }

    @Test func failedCurrencyChangeDoesNotRename() throws {
        let container = try makeContainer()
        let block = SpendingBlock(name: "Food", currency: .pln)
        container.mainContext.insert(block)
        let viewModel = EditBlockViewModel(
            block: block,
            repository: SwiftDataBlockRepository(context: container.mainContext),
            expenses: FailingExpenseRepository(),
            converter: FixedRateConverter(value: 1)
        )
        container.mainContext.insert(ExpenseTransaction(amount: 1, block: block))
        viewModel.newName = "Groceries"
        viewModel.newCurrency = .eur
        viewModel.exchangeRateString = "0.001"

        #expect(!viewModel.saveChanges())
        #expect(block.name == "Food")
        #expect(block.currencyCode == .pln)
        #expect(viewModel.errorMessage != nil)
    }
}
