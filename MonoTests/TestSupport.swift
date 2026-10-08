import Foundation
import SwiftData
@testable import Mono

// Shared helpers for the unit test suites.

/// Gregorian UTC calendar with fixed week rules, so date-based tests are deterministic.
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

/// Fixed rate for every pair except identity, so conversions are predictable.
struct FixedRateConverter: CurrencyConverter {
    let value: Decimal
    func rate(from source: Currency, to target: Currency) -> Decimal {
        source == target ? 1 : value
    }
}

/// Fresh in-memory store per test (spec §10). Tests hold the container for their whole run,
/// since a `ModelContext` doesn't keep its container (and store) alive.
@MainActor
func makeContainer() throws -> ModelContainer {
    try ModelContainer(
        for: SpendingBlock.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
}

@MainActor
func blocksByOrder(_ context: ModelContext) throws -> [SpendingBlock] {
    try context.fetch(FetchDescriptor<SpendingBlock>(sortBy: [SortDescriptor(\.order)]))
}
