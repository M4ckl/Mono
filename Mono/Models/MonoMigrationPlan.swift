import Foundation
import SwiftData

/// Ordered schema history. Append each new version and its stage; never remove old ones.
enum MonoMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self, SchemaV2.self, SchemaV3.self] }
    static var stages: [MigrationStage] { [migrateV1toV2, migrateV2toV3] }

    /// Adds the optional `ExpenseTransaction.name`; existing expenses keep `nil`.
    private static var migrateV2toV3: MigrationStage {
        .lightweight(fromVersion: SchemaV2.self, toVersion: SchemaV3.self)
    }

    /// Copies the `Double` amounts into `Decimal` (rounded to cents) and closes gaps in block order.
    private static var migrateV1toV2: MigrationStage {
        .custom(fromVersion: SchemaV1.self, toVersion: SchemaV2.self, willMigrate: nil) { context in
            for transaction in try context.fetch(FetchDescriptor<SchemaV2.ExpenseTransaction>()) {
                transaction.value = Decimal(storedDouble: transaction.legacyAmount)
            }
            let blocks = try context.fetch(FetchDescriptor<SchemaV2.SpendingBlock>(sortBy: [SortDescriptor(\.order)]))
            for (index, block) in blocks.enumerated() {
                block.order = index
            }
            try context.save()
        }
    }
}

extension ModelContainer {
    /// The app's container: the current versioned schema plus the migration plan.
    /// `url` is for tests; `inMemory: true` for in-memory tests. Only the default store is backed up.
    static func mono(url: URL? = nil, inMemory: Bool = false) throws -> ModelContainer {
        let configuration: ModelConfiguration
        let isAppStore = !inMemory && url == nil
        if inMemory {
            configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        } else {
            let storeURL = try url ?? storeURL()
            if isAppStore {
                StoreBackup.backUpIfNeeded(storeURL: storeURL, currentVersion: schemaVersion)
            }
            configuration = ModelConfiguration(url: storeURL)
        }
        let container = try ModelContainer(
            for: Schema(versionedSchema: CurrentSchema.self),
            migrationPlan: MonoMigrationPlan.self,
            configurations: configuration
        )
        if isAppStore {
            StoreBackup.markOpened(version: schemaVersion)
        }
        return container
    }

    private static var schemaVersion: String {
        let version = CurrentSchema.versionIdentifier
        return "\(version.major).\(version.minor).\(version.patch)"
    }

    /// Pinned to SwiftData's default location, where every existing install keeps its data.
    /// Never change it without moving the file, or users lose everything.
    private static func storeURL() throws -> URL {
        let directory = URL.applicationSupportDirectory
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appending(path: "default.store")
    }
}
