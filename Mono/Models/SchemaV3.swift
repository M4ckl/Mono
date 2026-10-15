import SwiftData

/// Adds the optional expense name (`ExpenseTransaction.name`). The models live in `SpendingBlock.swift` /
/// `ExpenseTransaction.swift`.
enum SchemaV3: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(3, 0, 0) }
    static var models: [any PersistentModel.Type] { [SpendingBlock.self, ExpenseTransaction.self] }
}

/// The schema the app runs on. Helpers live in extensions on these aliases, so they follow a version bump.
typealias CurrentSchema = SchemaV3
typealias SpendingBlock = CurrentSchema.SpendingBlock
typealias ExpenseTransaction = CurrentSchema.ExpenseTransaction
