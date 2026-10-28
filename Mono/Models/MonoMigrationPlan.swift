import Foundation
import SwiftData
import os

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
    /// `cloudKitDatabase: .none`: the app has the CloudKit entitlement (iCloud Backup), and SwiftData would
    /// otherwise turn on its own sync, which this schema doesn't support, and fail to open the store.
    static func mono(url: URL? = nil, inMemory: Bool = false) throws -> ModelContainer {
        let configuration: ModelConfiguration
        let isAppStore = !inMemory && url == nil
        if inMemory {
            configuration = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        } else {
            let storeURL = try url ?? storeURL()
            if isAppStore {
                protect(storeURL)
                StoreBackup.backUpIfNeeded(storeURL: storeURL, currentVersion: schemaVersion)
            }
            configuration = ModelConfiguration(url: storeURL, cloudKitDatabase: .none)
        }
        let container = try ModelContainer(
            for: Schema(versionedSchema: CurrentSchema.self),
            migrationPlan: MonoMigrationPlan.self,
            configurations: configuration
        )
        if isAppStore {
            StoreBackup.markOpened(version: schemaVersion)
            StoreBackup.pruneAfterOpen(storeURL: defaultStoreURL)
        }
        return container
    }

    private static var schemaVersion: String {
        let version = CurrentSchema.versionIdentifier
        return "\(version.major).\(version.minor).\(version.patch)"
    }

    /// Pinned to SwiftData's default location, where every existing install keeps its data.
    /// Never change it without moving the file, or users lose everything.
    static var defaultStoreURL: URL {
        URL.applicationSupportDirectory.appending(path: "default.store")
    }

    private static func storeURL() throws -> URL {
        try FileManager.default.createDirectory(at: URL.applicationSupportDirectory, withIntermediateDirectories: true)
        return defaultStoreURL
    }

    /// `.completeUnlessOpen`: the store can only be opened while the device is unlocked (the default protects it
    /// only until the first unlock), and the connection the app already holds keeps working after a lock, so a save
    /// or a widget refresh just after locking doesn't fail. The folder's class covers files SQLite creates later;
    /// existing ones are updated. `MonoApp` waits for protected data before opening. Failures are logged, not fatal.
    private static func protect(_ storeURL: URL) {
        let fileManager = FileManager.default
        let protection: [FileAttributeKey: Any] = [.protectionKey: FileProtectionType.completeUnlessOpen]
        let paths = [storeURL.deletingLastPathComponent().path(percentEncoded: false)]
            + ["", "-wal", "-shm"].map { storeURL.path(percentEncoded: false) + $0 }
        for path in paths where fileManager.fileExists(atPath: path) {
            do {
                try fileManager.setAttributes(protection, ofItemAtPath: path)
            } catch {
                Logger.persistence.error("Store protection failed: \(error)")
            }
        }
    }
}
