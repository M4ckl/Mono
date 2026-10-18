import Testing
import Foundation
import SwiftData
@testable import Mono

@MainActor
struct MonoMainViewModelTests {

    private let container: ModelContainer
    private let viewModel: MonoMainViewModel
    private let food: SpendingBlock
    private let travel: SpendingBlock

    init() throws {
        container = try makeContainer()
        let context = container.mainContext
        let blocks = SwiftDataBlockRepository(context: context)
        food = try blocks.create(name: "Food", currency: .pln)
        travel = try blocks.create(name: "Travel", currency: .eur)
        viewModel = MonoMainViewModel(
            blocks: blocks,
            expenses: SwiftDataExpenseRepository(context: context, converter: FixedRateConverter(value: 4))
        )
    }

    @Test func amountIsSanitisedOnInput() {
        viewModel.amountString = "007"
        #expect(viewModel.amountString == "7")
    }

    @Test func canSaveNeedsAPositiveAmountAndABlock() {
        viewModel.amountString = "5"
        #expect(!viewModel.canSave)
        viewModel.syncSelection([food, travel])
        #expect(viewModel.canSave)
        viewModel.amountString = "0"
        #expect(!viewModel.canSave)
    }

    @Test func selectionDefaultsToFirstAndFollowsDeletion() {
        viewModel.syncSelection([food, travel])
        #expect(viewModel.selectedBlock(in: [food, travel]) === food)

        viewModel.syncSelection([travel])
        #expect(viewModel.selectedBlock(in: [travel]) === travel)
        #expect(viewModel.currency == .eur)
    }

    @Test func addSavesConvertedAndKeepsBlockAndCurrency() {
        viewModel.syncSelection([food, travel])
        viewModel.currency = .usd
        viewModel.amountString = "2,5"

        #expect(viewModel.addExpense(in: [food, travel]))

        #expect(food.transactions.map(\.amount) == [10])
        #expect(viewModel.amountString.isEmpty)
        #expect(viewModel.currency == .usd)
        #expect(viewModel.selectedBlock(in: [food, travel]) === food)
        #expect(viewModel.showAdded)
        #expect(viewModel.savedCount == 1)
    }

    @Test func trendsAndBlocksNeverOpenTogether() {
        viewModel.openTrends()
        viewModel.openBlocks()
        #expect(viewModel.showTrends && !viewModel.showBlocks)

        viewModel.closeTrends()
        viewModel.openBlocks()
        viewModel.openTrends()
        #expect(viewModel.showBlocks && !viewModel.showTrends)
    }

    @Test func nameSuggestionsComeFromTheSelectedBlockOnly() throws {
        let expenses = SwiftDataExpenseRepository(context: container.mainContext, converter: FixedRateConverter(value: 4))
        try expenses.add(amount: 5, in: .pln, name: "Coffee", to: food, at: date(2026, 1, 1))
        try expenses.add(amount: 5, in: .eur, name: "Hotel", to: travel, at: date(2026, 1, 1))
        viewModel.selectBlock(food)

        #expect(viewModel.nameSuggestions(matching: "", in: [food, travel]) == ["Coffee"])
        #expect(viewModel.nameSuggestions(matching: "ho", in: [food, travel]).isEmpty)
    }

    @Test func nameSuggestionsIncludeAnExpenseJustAdded() throws {
        viewModel.selectBlock(food)
        #expect(viewModel.nameSuggestions(matching: "", in: [food, travel]).isEmpty)

        viewModel.amountString = "5"
        viewModel.expenseName = "Lunch"
        #expect(viewModel.addExpense(in: [food, travel]))

        #expect(viewModel.nameSuggestions(matching: "", in: [food, travel]) == ["Lunch"])
    }

    @Test func applySuggestionFillsTheName() {
        viewModel.applySuggestion("Groceries")
        #expect(viewModel.expenseName == "Groceries")
    }

    @Test func eachWidgetEntryRequestIsTakenOnce() {
        #expect(!viewModel.takeEntryRequest())
        viewModel.requestExpenseEntry()
        #expect(viewModel.takeEntryRequest())
        #expect(!viewModel.takeEntryRequest())
    }
}
