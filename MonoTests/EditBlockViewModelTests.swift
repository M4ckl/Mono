import Testing
import Foundation
import SwiftData
@testable import Mono

@MainActor
struct EditBlockViewModelTests {

    private let container: ModelContainer
    private let viewModel: EditBlockViewModel
    private let block: SpendingBlock

    init() throws {
        container = try makeContainer()
        let context = container.mainContext
        block = SpendingBlock(name: "Food", currency: .pln)
        context.insert(block)
        let converter = FixedRateConverter(value: try #require(Decimal(string: "0.25")))
        viewModel = EditBlockViewModel(
            block: block,
            repository: SwiftDataBlockRepository(context: context),
            expenses: SwiftDataExpenseRepository(context: context, converter: converter),
            converter: converter
        )
    }

    @Test func renameCountsAsChangeButWhitespaceDoesNot() throws {
        #expect(!viewModel.hasChanges)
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
        #expect(viewModel.hasChanges)
        #expect(viewModel.exchangeRateString == "0.25")
        #expect(viewModel.isValid)

        viewModel.exchangeRateString = "0"
        #expect(viewModel.parsedRate == nil)
        #expect(!viewModel.isValid)
    }

    @Test func prefilledRateKeepsFourDecimals() throws {
        let block = SpendingBlock(name: "Yen", currency: .pln)
        container.mainContext.insert(block)
        let viewModel = EditBlockViewModel(
            block: block,
            repository: SwiftDataBlockRepository(context: container.mainContext),
            expenses: SwiftDataExpenseRepository(context: container.mainContext, converter: StaticRatesConverter()),
            converter: FixedRateConverter(value: try #require(Decimal(string: "0.0067")))
        )
        viewModel.newCurrency = .usd
        #expect(viewModel.exchangeRateString == "0.0067")
    }

    // Input is filtered to digits and separators first, so "-1" arrives as "1".
    @Test(arguments: [("1,5", Decimal(string: "1.5")), ("2.25", Decimal(string: "2.25")), ("abc", nil), ("-1", Decimal(1))])
    func parsedRate(input: String, expected: Decimal?) throws {
        viewModel.exchangeRateString = input
        #expect(viewModel.parsedRate == expected)
    }

    @Test(arguments: ["0.0009", "1000.01"])
    func rateOutsideAllowedRangeIsInvalid(input: String) throws {
        viewModel.newCurrency = .eur
        viewModel.exchangeRateString = input
        #expect(viewModel.parsedRate == nil)
        #expect(!viewModel.isValid)
    }

    @Test func rateInputKeepsDigitsAndSeparatorsOnly() throws {
        viewModel.exchangeRateString = "1a,5 x"
        #expect(viewModel.exchangeRateString == "1,5")
    }

    /// A second separator is dropped as it's typed, so "1.2.3" can't silently parse as 1.2.
    @Test(arguments: [("1.2.3", "1.23"), ("1,2,3", "1,23"), ("1..5", "1.5"), ("004.30", "4.30")])
    func rateKeepsOneSeparator(input: String, shown: String) throws {
        viewModel.exchangeRateString = input
        #expect(viewModel.exchangeRateString == shown)
        #expect(viewModel.parsedRate == dec(shown.replacingOccurrences(of: ",", with: ".")))
    }

    @Test func saveChangesRenamesAndConvertsHistory() throws {
        for (amount, day) in [(Decimal(43), 1), (Decimal(5), 2)] {
            container.mainContext.insert(ExpenseTransaction(amount: amount, date: date(2026, 9, day), block: block))
        }
        viewModel.newName = "Groceries"
        viewModel.newCurrency = .eur
        viewModel.exchangeRateString = "0.25"

        #expect(viewModel.saveChanges())
        #expect(block.name == "Groceries")
        #expect(block.currencyCode == .eur)
        #expect(block.transactions.map(\.amount).sorted() == [dec("1.25"), dec("10.75")])
    }

    @Test func prefilledRateKeepsSixFractionDigits() throws {
        let converter = FixedRateConverter(value: dec("0.006133"))
        let context = container.mainContext
        let model = EditBlockViewModel(
            block: block,
            repository: SwiftDataBlockRepository(context: context),
            expenses: SwiftDataExpenseRepository(context: context, converter: converter),
            converter: converter
        )
        model.newCurrency = .eur
        #expect(model.exchangeRateString == "0.006133")
        #expect(model.parsedRate == dec("0.006133"))
    }
}
