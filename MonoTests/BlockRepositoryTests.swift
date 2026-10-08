import Testing
import Foundation
import SwiftData
@testable import Mono

@MainActor
struct BlockRepositoryTests {

    @Test func createAppendsAfterHighestOrderEvenAfterDelete() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let repository = SwiftDataBlockRepository(context: context)
        let first = try repository.create(name: "A", currency: .pln)
        try repository.create(name: "B", currency: .pln)
        try repository.create(name: "C", currency: .pln)

        try repository.delete(first)
        try context.save()
        let added = try repository.create(name: "D", currency: .pln)

        let orders = try blocksByOrder(context).map(\.order)
        #expect(added.order == 3)
        #expect(Set(orders).count == orders.count)
    }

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
        try context.save()

        try repository.delete(block)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<ExpenseTransaction>()) == 0)
    }

    @Test func changeCurrencyConvertsAndRoundsHistory() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let repository = SwiftDataBlockRepository(context: context)
        let block = try repository.create(name: "A", currency: .pln)
        context.insert(ExpenseTransaction(amount: 10, block: block))
        context.insert(ExpenseTransaction(amount: 3.33, block: block))

        try repository.changeCurrency(block, to: .eur, rate: try #require(Decimal(string: "0.237")))

        #expect(block.currencyCode == .eur)
        #expect(block.transactions.map(\.amount).sorted() == [0.79, 2.37])
    }
}
