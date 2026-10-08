import Testing
import Foundation
import SwiftData
@testable import Mono

@MainActor
struct EditBlockViewModelTests {

    /// Held for the whole test: a discarded container tears down the store and SwiftData traps on model access.
    private let container: ModelContainer
    private let viewModel: EditBlockViewModel

    init() throws {
        container = try makeContainer()
        let context = container.mainContext
        let block = SpendingBlock(name: "Food", currency: .pln)
        context.insert(block)
        let converter = FixedRateConverter(value: try #require(Decimal(string: "0.25")))
        viewModel = EditBlockViewModel(
            block: block,
            repository: SwiftDataBlockRepository(context: context),
            expenses: SwiftDataExpenseRepository(context: context, converter: converter),
            converter: converter
        )
    }

    @Test func noChangesHidesSave() throws {
        #expect(!viewModel.hasChanges)
    }

    @Test func renameCountsAsChangeButWhitespaceDoesNot() throws {
        viewModel.newName = "  Food  "
        #expect(!viewModel.hasChanges)
        viewModel.newName = "Groceries"
        #expect(viewModel.hasChanges)
    }

    @Test func emptyNameIsInvalid() throws {
        viewModel.newName = "   "
        #expect(!viewModel.isValid)
    }

    @Test func currencyChangePrefillsRateAndRequiresValidRate() throws {
        viewModel.newCurrency = .eur
        viewModel.updateExchangeRate()
        #expect(viewModel.hasChanges)
        #expect(viewModel.exchangeRateString == "0.25")
        #expect(viewModel.isValid)

        viewModel.exchangeRateString = "0"
        #expect(viewModel.parsedRate == nil)
        #expect(!viewModel.isValid)
    }

    @Test(arguments: [("1,5", Decimal(string: "1.5")), ("2.25", Decimal(string: "2.25")), ("abc", nil), ("-1", nil)])
    func parsedRate(input: String, expected: Decimal?) throws {
        viewModel.exchangeRateString = input
        #expect(viewModel.parsedRate == expected)
    }
}
