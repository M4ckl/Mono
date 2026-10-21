import Testing
import Foundation
import SwiftData
@testable import Mono

@MainActor
struct BlockRepositoryTests {

    @Test func reorderRewritesContiguousOrder() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let repository = SwiftDataBlockRepository(context: context)
        let a = try repository.create(name: "A", currency: .pln)
        let b = try repository.create(name: "B", currency: .pln)
        let c = try repository.create(name: "C", currency: .pln)

        try repository.reorder([c, a, b])

        #expect(try blocksByOrder(context).map(\.name) == ["C", "A", "B"])
        #expect([c.order, a.order, b.order] == [Int]([0, 1, 2]))
    }

    @Test func deleteCascadesToTransactions() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let repository = SwiftDataBlockRepository(context: context)
        let block = try repository.create(name: "A", currency: .pln)
        context.insert(ExpenseTransaction(amount: 10, block: block))

        try repository.delete(block)

        #expect(try context.fetchCount(FetchDescriptor<ExpenseTransaction>()) == 0)
    }

    @Test func changeCurrencyConvertsAndRoundsHistory() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let repository = SwiftDataBlockRepository(context: context)
        let block = try repository.create(name: "A", currency: .pln)
        context.insert(ExpenseTransaction(amount: 10, block: block))
        context.insert(ExpenseTransaction(amount: dec("3.33"), block: block))

        try repository.changeCurrency(block, to: .eur, rate: try #require(Decimal(string: "0.237")))

        #expect(block.currencyCode == .eur)
        #expect(block.transactions.map(\.amount).sorted() == [dec("0.79"), dec("2.37")])
    }

    @Test func createRenameAndDeleteSaveImmediately() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let repository = SwiftDataBlockRepository(context: context)

        let block = try repository.create(name: "A", currency: .pln)
        #expect(!context.hasChanges)
        try repository.rename(block, to: "B")
        #expect(!context.hasChanges)
        try repository.delete(block)
        #expect(!context.hasChanges)
    }

    @Test(arguments: [
        ("0.0001", PersistenceError.rateOutOfRange),
        ("1001", .rateOutOfRange),
        ("0.001", .conversionZeroesAmounts)
    ])
    func changeCurrencyRejectsInvalidConversion(rate: String, error: PersistenceError) throws {
        let container = try makeContainer()
        let context = container.mainContext
        let repository = SwiftDataBlockRepository(context: context)
        let block = try repository.create(name: "A", currency: .pln)
        context.insert(ExpenseTransaction(amount: 100, block: block))
        context.insert(ExpenseTransaction(amount: 1, block: block))

        #expect(throws: error) {
            try repository.changeCurrency(block, to: .eur, rate: try #require(Decimal(string: rate)))
        }
        #expect(block.currencyCode == .pln)
        #expect(block.transactions.map(\.amount).sorted() == [1, 100])
    }

    @Test func deleteClosesOrderGapsAndCreateAppends() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let repository = SwiftDataBlockRepository(context: context)
        try repository.create(name: "A", currency: .pln)
        let b = try repository.create(name: "B", currency: .pln)
        try repository.create(name: "C", currency: .pln)

        try repository.delete(b)
        #expect(try blocksByOrder(context).map(\.order) == [0, 1])
        #expect(try blocksByOrder(context).map(\.name) == ["A", "C"])

        let added = try repository.create(name: "D", currency: .pln)
        #expect(added.order == 2)
    }

    @Test func deleteAllRemovesBlocksAndTransactions() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let repository = SwiftDataBlockRepository(context: context)
        let block = try repository.create(name: "A", currency: .pln)
        try repository.create(name: "B", currency: .eur)
        context.insert(ExpenseTransaction(amount: 5, block: block))

        try repository.deleteAll()

        #expect(try context.fetchCount(FetchDescriptor<SpendingBlock>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<ExpenseTransaction>()) == 0)
        #expect(!context.hasChanges)
    }

    @Test func equalOrderFallsBackToCreationTime() throws {
        let container = try makeContainer()
        let context = container.mainContext
        context.insert(SpendingBlock(name: "Later", currency: .pln, order: 0, createdAt: date(2026, 9, 2)))
        context.insert(SpendingBlock(name: "Earlier", currency: .pln, order: 0, createdAt: date(2026, 9, 1)))

        let sorted = try context.fetch(FetchDescriptor<SpendingBlock>(sortBy: SpendingBlock.displayOrder))

        #expect(sorted.map(\.name) == ["Earlier", "Later"])
    }

    @Test func unknownCurrencyIsNotGuessedAndCanBeReplaced() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let repository = SwiftDataBlockRepository(context: context)
        let block = try repository.create(name: "A", currency: .pln)
        block.currency = "XYZ"
        context.insert(ExpenseTransaction(amount: 10, block: block))

        #expect(block.currencyCode == nil)
        try repository.changeCurrency(block, to: .eur, rate: 2)

        #expect(block.currencyCode == .eur)
        #expect(block.transactions.map(\.amount) == [20])
    }

    @Test func namesAreTrimmedAndMustNotBeEmpty() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let repository = SwiftDataBlockRepository(context: context)

        let block = try repository.create(name: "  Food \n", currency: .pln)
        #expect(block.name == "Food")

        #expect(throws: PersistenceError.emptyName) { try repository.create(name: "   ", currency: .pln) }
        #expect(throws: PersistenceError.emptyName) { try repository.rename(block, to: " ") }
        #expect(block.name == "Food")
        #expect(try context.fetchCount(FetchDescriptor<SpendingBlock>()) == 1)
    }

    @Test func totalsFollowTheGivenDayNotTheClock() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let block = SpendingBlock(name: "A", currency: .pln)
        context.insert(block)
        context.insert(ExpenseTransaction(amount: 5, date: date(2026, 9, 14), block: block))
        context.insert(ExpenseTransaction(amount: 7, date: date(2026, 9, 15, hour: 9), block: block))

        let totals = block.totals(on: date(2026, 9, 15), calendar: calendar)
        let nextDay = block.totals(on: date(2026, 9, 16), calendar: calendar)

        #expect(totals.day == 7 && totals.previousDay == 5)
        #expect(nextDay.day == 0 && nextDay.previousDay == 7)
    }

    @Test func refusesAConversionThatMakesAmountsTooLarge() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let repository = SwiftDataBlockRepository(context: context)
        let block = try repository.create(name: "Big", currency: .pln)
        try SwiftDataExpenseRepository(context: context, converter: FixedRateConverter(value: 1))
            .add(amount: dec("2000000000000"), in: .pln, name: nil, to: block, at: date(2026, 1, 1))

        #expect(throws: PersistenceError.conversionTooLarge) {
            try repository.changeCurrency(block, to: .usd, rate: 1000)
        }
        #expect(block.currencyCode == .pln)
        #expect(block.transactions.first?.amount == dec("2000000000000"))
    }

    @Test(arguments: ["food", " FOOD ", "Food"])
    func containsBlockMatchesNormalizedCaseInsensitive(query: String) throws {
        let container = try makeContainer()
        let repository = SwiftDataBlockRepository(context: container.mainContext)
        try repository.create(name: "Food", currency: .pln)

        #expect(try repository.containsBlock(named: query))
    }

    @Test func containsBlockIgnoresDiacritics() throws {
        let container = try makeContainer()
        let repository = SwiftDataBlockRepository(context: container.mainContext)
        try repository.create(name: "Café", currency: .pln)

        #expect(try repository.containsBlock(named: "cafe"))
    }

    @Test(arguments: ["", "   ", "Fo", "Food2"])
    func containsBlockIsFalseForEmptyOrDifferentNames(query: String) throws {
        let container = try makeContainer()
        let repository = SwiftDataBlockRepository(context: container.mainContext)
        try repository.create(name: "Food", currency: .pln)

        #expect(try !repository.containsBlock(named: query))
    }

    @Test func containsBlockIsFalseWithNoBlocks() throws {
        let container = try makeContainer()
        let repository = SwiftDataBlockRepository(context: container.mainContext)

        #expect(try !repository.containsBlock(named: "Food"))
    }
}
