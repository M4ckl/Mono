import Foundation
import SwiftData

extension SchemaV3 {
    @Model
    final class ExpenseTransaction {
        var id: UUID
        /// V1's `Double` amount, kept only so the V1 → V2 stage can read it. Use `amount`.
        @Attribute(originalName: "amount") var legacyAmount: Double = 0
        /// The amount in the block's currency. A new name: Core Data can't change a column's type in place.
        var value: Decimal = 0
        var date: Date
        /// Time zone the expense was entered in; `nil` for expenses migrated from V1.
        var timeZoneID: String?
        /// What the expense was for (`ExpenseName`, max 28 characters); `nil` shows as "Expense".
        var name: String?

        var block: SpendingBlock?

        init(amount: Decimal, name: String? = nil, date: Date = Date(), timeZone: TimeZone? = nil, block: SpendingBlock? = nil) {
            self.id = UUID()
            self.value = amount
            self.name = name
            self.date = date
            self.timeZoneID = timeZone?.identifier
            self.block = block
        }
    }
}

extension ExpenseTransaction {
    var amount: Decimal {
        get { value }
        set { value = newValue }
    }

    /// `false` once deleted. A row animating out (`SwipeToDeleteRow`) must not read a deleted model's
    /// properties; see `SpendingBlock.isAlive`.
    var isAlive: Bool {
        !isDeleted && modelContext != nil
    }

    var timeZone: TimeZone? {
        timeZoneID.flatMap(TimeZone.init(identifier:))
    }

    var entry: SpendingEntry {
        SpendingEntry(amount: amount, date: date, timeZone: timeZone)
    }
}
