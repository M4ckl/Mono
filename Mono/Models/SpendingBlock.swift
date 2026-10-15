import Foundation
import Synchronization
import SwiftData
import os

extension SchemaV3 {
    @Model
    final class SpendingBlock {
        var id: UUID
        var name: String
        var currency: String
        var order: Int
        /// Tie-breaker for equal `order`. Blocks migrated from V1 get `distantPast`.
        var createdAt: Date = Date.distantPast

        @Relationship(deleteRule: .cascade, inverse: \ExpenseTransaction.block)
        var transactions: [ExpenseTransaction] = []

        init(name: String, currency: Currency, order: Int = 0, createdAt: Date = .now) {
            self.id = UUID()
            self.name = name
            self.currency = currency.rawValue
            self.order = order
            self.createdAt = createdAt
        }
    }
}

extension SpendingBlock {
    /// The one sort used by every block list: user order, then creation time.
    static var displayOrder: [SortDescriptor<SpendingBlock>] {
        [SortDescriptor(\.order), SortDescriptor(\.createdAt)]
    }

    /// `nil` (logged once per code) when the stored code isn't a known `Currency`, so nothing converts with a guessed one.
    var currencyCode: Currency? {
        guard let code = Currency(rawValue: currency) else {
            let raw = currency
            if Self.loggedUnknownCodes.withLock({ $0.insert(raw).inserted }) {
                Logger.persistence.fault("Block has unknown currency code \(raw, privacy: .public)")
            }
            return nil
        }
        return code
    }

    private static let loggedUnknownCodes = Mutex<Set<String>>([])

    /// `false` once the block is deleted. A view still animating out must not read a deleted model's
    /// properties: SwiftData can trap when the backing data is gone.
    var isAlive: Bool {
        !isDeleted && modelContext != nil
    }

    /// The total of `day` and of the day before it, for the card's comparison. `day` comes from the
    /// view (refreshed by `onDayChange`), so the card doesn't keep yesterday's "today" after midnight.
    func totals(on day: Date, calendar: Calendar = .current) -> (day: Decimal, previousDay: Decimal) {
        let previous = calendar.date(byAdding: .day, value: -1, to: day) ?? day
        return (total(onDayOf: day, calendar: calendar), total(onDayOf: previous, calendar: calendar))
    }

    /// Sum of the expenses entered on `day`'s calendar day, each judged in its own time zone.
    func total(onDayOf day: Date, calendar: Calendar = .current) -> Decimal {
        let target = calendar.dateComponents([.year, .month, .day], from: day)
        return transactions
            .map(\.entry)
            .filter { $0.isOnDay(target, calendar: calendar) }
            .reduce(0) { $0 + $1.amount }
    }
}
