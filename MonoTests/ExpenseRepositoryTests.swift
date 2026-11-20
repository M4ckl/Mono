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

        try repository.add(amount: 10, in: .eur, name: nil, to: block, at: .now)

        #expect(block.transactions.map(\.amount) == [dec("43.33")])
    }

    @Test func addInBlockCurrencyKeepsAmountAndSavesImmediately() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let block = SpendingBlock(name: "A", currency: .pln)
        context.insert(block)
        let repository = SwiftDataExpenseRepository(context: context, converter: FixedRateConverter(value: 4))

        try repository.add(amount: dec("12.5"), in: .pln, name: nil, to: block, at: .now)

        #expect(block.transactions.map(\.amount) == [dec("12.5")])
        #expect(!context.hasChanges)
    }

    @Test func addRejectsAmountThatConvertsToZero() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let block = SpendingBlock(name: "A", currency: .usd)
        context.insert(block)
        let repository = SwiftDataExpenseRepository(context: context, converter: FixedRateConverter(value: try #require(Decimal(string: "0.25"))))

        #expect(throws: PersistenceError.amountTooSmall(.usd)) {
            try repository.add(amount: dec("0.01"), in: .pln, name: nil, to: block, at: .now)
        }
        #expect(block.transactions.isEmpty)
    }

    @Test func addRejectsBlockWithUnknownCurrency() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let block = SpendingBlock(name: "A", currency: .pln)
        block.currency = "XYZ"
        context.insert(block)
        let repository = SwiftDataExpenseRepository(context: context, converter: FixedRateConverter(value: 4))

        #expect(throws: PersistenceError.unknownCurrency("XYZ")) {
            try repository.add(amount: 10, in: .usd, name: nil, to: block, at: .now)
        }
        #expect(block.transactions.isEmpty)
    }

    @Test func addStoresEntryTimeZone() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let block = SpendingBlock(name: "A", currency: .pln)
        context.insert(block)
        let repository = SwiftDataExpenseRepository(context: context, converter: FixedRateConverter(value: 4))

        try repository.add(amount: 1, in: .pln, name: nil, to: block, at: .now)

        #expect(block.transactions.first?.timeZoneID == TimeZone.current.identifier)
    }

    @Test func deletedTransactionIsNoLongerAlive() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let block = SpendingBlock(name: "A", currency: .pln)
        context.insert(block)
        let repository = SwiftDataExpenseRepository(context: context, converter: StaticRatesConverter())
        try repository.add(amount: 1, in: .pln, name: nil, to: block, at: .now)
        let transaction = try #require(block.transactions.first)
        #expect(transaction.isAlive)

        try repository.delete(transaction)

        #expect(!transaction.isAlive)
    }

    @Test func addRefusesAConvertedAmountAboveTheLimit() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let block = SpendingBlock(name: "A", currency: .pln)
        context.insert(block)
        let repository = SwiftDataExpenseRepository(context: context, converter: FixedRateConverter(value: 1000))

        #expect(throws: PersistenceError.conversionTooLarge) {
            try repository.add(amount: dec("2000000000000"), in: .eur, name: nil, to: block, at: .now)
        }
        #expect(block.transactions.isEmpty)
    }
}
