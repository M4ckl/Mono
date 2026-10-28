import Testing
import Foundation
import SwiftData
@testable import Mono

@MainActor
struct PersistenceTests {

    private let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    private var storeURL: URL { directory.appending(path: "test.store") }

    init() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    @Test func dataSurvivesReopeningTheStore() throws {
        do {
            let container = try ModelContainer.mono(url: storeURL)
            let context = container.mainContext
            let block = try SwiftDataBlockRepository(context: context).create(name: "Food", currency: .pln)
            try SwiftDataExpenseRepository(context: context, converter: FixedRateConverter(value: 1))
                .add(amount: dec("12.34"), in: .pln, name: nil, to: block, at: .now)
        }

        let reopened = try ModelContainer.mono(url: storeURL)
        let blocks = try reopened.mainContext.fetch(FetchDescriptor<SpendingBlock>())
        #expect(blocks.map(\.name) == ["Food"])
        #expect(blocks.first?.transactions.map(\.amount) == [dec("12.34")])
    }

    @Test func migratesV1DoublesToDecimalAndClosesOrderGaps() throws {
        do {
            let v1 = try ModelContainer(
                for: Schema(versionedSchema: SchemaV1.self),
                configurations: ModelConfiguration(url: storeURL, cloudKitDatabase: .none)
            )
            let context = v1.mainContext
            let food = SchemaV1.SpendingBlock(name: "Food", currency: .pln, order: 3)
            let fun = SchemaV1.SpendingBlock(name: "Fun", currency: .eur, order: 7)
            context.insert(food)
            context.insert(fun)
            context.insert(SchemaV1.ExpenseTransaction(amount: 1.01, block: food))
            context.insert(SchemaV1.ExpenseTransaction(amount: 3.33, block: fun))
            try context.save()
        }

        let migrated = try ModelContainer.mono(url: storeURL)
        let blocks = try migrated.mainContext.fetch(FetchDescriptor<SpendingBlock>(sortBy: SpendingBlock.displayOrder))
        #expect(blocks.map(\.name) == ["Food", "Fun"])
        #expect(blocks.map(\.order) == [0, 1])
        #expect(blocks.map { $0.transactions.map(\.amount) } == [[dec("1.01")], [dec("3.33")]])
        #expect(blocks.flatMap(\.transactions).allSatisfy { $0.timeZoneID == nil })
    }

    @Test func migratesV2KeepingExpensesWithoutAName() throws {
        do {
            let v2 = try ModelContainer(
                for: Schema(versionedSchema: SchemaV2.self),
                configurations: ModelConfiguration(url: storeURL, cloudKitDatabase: .none)
            )
            let context = v2.mainContext
            let food = SchemaV2.SpendingBlock(name: "Food", currency: .pln)
            context.insert(food)
            context.insert(SchemaV2.ExpenseTransaction(amount: dec("7.5"), timeZone: .gmt, block: food))
            try context.save()
        }

        let migrated = try ModelContainer.mono(url: storeURL)
        let transactions = try migrated.mainContext.fetch(FetchDescriptor<ExpenseTransaction>())
        #expect(transactions.map(\.amount) == [dec("7.5")])
        #expect(transactions.map(\.name) == [nil])
        #expect(transactions.first?.block?.name == "Food")
    }
}
