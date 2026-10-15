import Foundation
import SwiftData

/// Baseline schema: the store layout shipped before versioning. **Frozen**: never edit these models,
/// `MonoMigrationPlan` needs them exactly as shipped to open old stores (spec §5.2).
enum SchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    static var models: [any PersistentModel.Type] { [SpendingBlock.self, ExpenseTransaction.self] }

    @Model
    final class SpendingBlock {
        var id: UUID
        var name: String
        var currency: String
        var order: Int

        @Relationship(deleteRule: .cascade, inverse: \ExpenseTransaction.block)
        var transactions: [ExpenseTransaction] = []

        init(name: String, currency: Currency, order: Int = 0) {
            self.id = UUID()
            self.name = name
            self.currency = currency.rawValue
            self.order = order
        }
    }

    @Model
    final class ExpenseTransaction {
        var id: UUID
        var amount: Double
        var date: Date

        var block: SpendingBlock?

        init(amount: Double, date: Date = Date(), block: SpendingBlock? = nil) {
            self.id = UUID()
            self.amount = amount
            self.date = date
            self.block = block
        }
    }
}
