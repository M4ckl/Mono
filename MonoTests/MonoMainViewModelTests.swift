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

    @Test func enteringTwoPaneClosesTrends() {
        viewModel.openTrends()
        viewModel.enterTwoPane()
        #expect(!viewModel.showTrends && !viewModel.showBlocks)
    }

    @Test func enteringTwoPaneClosesBlocks() {
        viewModel.openBlocks()
        viewModel.enterTwoPane()
        #expect(!viewModel.showTrends && !viewModel.showBlocks)
    }

    @Test func enteringTwoPaneWithNothingOpenChangesNothing() {
        viewModel.enterTwoPane()
        #expect(!viewModel.showTrends && !viewModel.showBlocks)
    }

    @Test func eachWidgetEntryRequestIsTakenOnce() {
        #expect(!viewModel.takeEntryRequest())
        viewModel.requestExpenseEntry()
        #expect(viewModel.takeEntryRequest())
        #expect(!viewModel.takeEntryRequest())
    }

    // MARK: Main currencies

    private final class CurrencyBox { var main: [Currency]; init(_ main: [Currency]) { self.main = main } }

    private func makeViewModel(main: CurrencyBox) -> MonoMainViewModel {
        let context = container.mainContext
        return MonoMainViewModel(
            blocks: SwiftDataBlockRepository(context: context),
            expenses: SwiftDataExpenseRepository(context: context, converter: FixedRateConverter(value: 4)),
            defaultCurrency: { .pln },
            mainCurrencies: { main.main }
        )
    }

    @Test func selectBlockKeepsItsCurrencyWhenMain() {
        let sut = makeViewModel(main: CurrencyBox([.pln, .eur]))
        sut.selectBlock(travel)
        #expect(sut.currency == .eur)
    }

    @Test func selectBlockUsesDefaultCurrencyWhenBlockCurrencyIsNotMain() {
        let sut = makeViewModel(main: CurrencyBox([.pln, .usd]))
        sut.currency = .usd
        sut.selectBlock(travel)
        #expect(sut.currency == .pln)
    }

    @Test func syncCurrencySwitchesToDefaultWhenCurrencyWasRemoved() {
        let main = CurrencyBox([.pln, .eur])
        let sut = makeViewModel(main: main)
        sut.currency = .eur
        main.main = [.pln, .usd]
        sut.syncCurrency()
        #expect(sut.currency == .pln)
    }

    @Test func syncCurrencyLeavesCurrencyThatIsStillMain() {
        let main = CurrencyBox([.pln, .eur])
        let sut = makeViewModel(main: main)
        sut.currency = .eur
        main.main = [.eur, .usd]
        sut.syncCurrency()
        #expect(sut.currency == .eur)
    }
}
