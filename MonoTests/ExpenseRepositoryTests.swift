import Testing
import Foundation
import SwiftData
@testable import Mono

@MainActor
struct ExpenseRepositoryTests {

    @Test func addConvertsToBlockCurrencyAndRoundsToCents() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let block = SpendingBlock(name: "A", currency: .pln)
        context.insert(block)
        let repository = SwiftDataExpenseRepository(context: context, converter: FixedRateConverter(value: try #require(Decimal(string: "4.333"))))

        try repository.add(amount: 10, in: .eur, to: block, at: .now)

        #expect(block.transactions.map(\.amount) == [43.33])
    }

    @Test func addInBlockCurrencyKeepsAmount() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let block = SpendingBlock(name: "A", currency: .pln)
        context.insert(block)
        let repository = SwiftDataExpenseRepository(context: context, converter: FixedRateConverter(value: 4))

        try repository.add(amount: 12.5, in: .pln, to: block, at: .now)

        #expect(block.transactions.map(\.amount) == [12.5])
    }
}
