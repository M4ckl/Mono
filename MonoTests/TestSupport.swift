import Foundation
import SwiftData
@testable import Mono

let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
    calendar.locale = Locale(identifier: "en_US_POSIX")
    calendar.firstWeekday = 2
    calendar.minimumDaysInFirstWeek = 1
    return calendar
}()

func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)) ?? .distantPast
}

struct FixedRateConverter: CurrencyConverter {
    let value: Decimal
    func rate(from source: Currency, to target: Currency) -> Decimal {
        source == target ? 1 : value
    }
}

/// Hold the container for the whole test: a discarded container tears down the store and SwiftData traps on model access.
@MainActor
func makeContainer() throws -> ModelContainer {
    try .mono(inMemory: true)
}

@MainActor
func blocksByOrder(_ context: ModelContext) throws -> [SpendingBlock] {
    try context.fetch(FetchDescriptor<SpendingBlock>(sortBy: [SortDescriptor(\.order)]))
}

/// Exact decimal from text; a `Double` literal like `0.79` isn't exactly representable.
func dec(_ text: String) -> Decimal {
    Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")) ?? .nan
}

struct TestFailure: Error {}

struct FailingBlockRepository: BlockRepository {
    func create(name: String, currency: Currency) throws -> SpendingBlock { throw TestFailure() }
    func rename(_ block: SpendingBlock, to name: String) throws { throw TestFailure() }
    func changeCurrency(_ block: SpendingBlock, to currency: Currency, rate: Decimal) throws { throw TestFailure() }
    func reorder(_ blocks: [SpendingBlock]) throws { throw TestFailure() }
    func delete(_ block: SpendingBlock) throws { throw TestFailure() }
    func deleteAll() throws { throw TestFailure() }
    func containsBlock(named name: String) throws -> Bool { throw TestFailure() }
}

struct FailingExpenseRepository: ExpenseRepository {
    func add(amount: Decimal, in currency: Currency, name: String?, to block: SpendingBlock, at date: Date) throws { throw TestFailure() }
    func delete(_ transaction: ExpenseTransaction) throws { throw TestFailure() }
}
