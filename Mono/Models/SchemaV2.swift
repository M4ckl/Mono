import Foundation
import SwiftData

/// Decimal money (`ExpenseTransaction.value`), `SpendingBlock.createdAt` and the entry time zone
/// (`ExpenseTransaction.timeZoneID`). **Frozen**: never edit these models, `MonoMigrationPlan` needs
/// them exactly as shipped to open V2 stores (spec §5.2).
enum SchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }
    static var models: [any PersistentModel.Type] { [SpendingBlock.self, ExpenseTransaction.self] }

    @Model
    final class SpendingBlock {
        var id: UUID
        var name: String
        var currency: String
        var order: Int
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

    @Model
    final class ExpenseTransaction {
        var id: UUID
        @Attribute(originalName: "amount") var legacyAmount: Double = 0
        var value: Decimal = 0
        var date: Date
        var timeZoneID: String?

        var block: SpendingBlock?

        init(amount: Decimal, date: Date = Date(), timeZone: TimeZone? = nil, block: SpendingBlock? = nil) {
            self.id = UUID()
            self.value = amount
            self.date = date
            self.timeZoneID = timeZone?.identifier
            self.block = block
        }
    }
}
