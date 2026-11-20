import CloudKit
import Foundation

/// What Settings shows about the iCloud backup without downloading it.
nonisolated struct CloudBackupInfo: Equatable, Sendable {
    var createdAt: Date
    var blockCount: Int
    var expenseCount: Int
}

/// Where the encoded `BackupArchive` lives: the newest backup plus the last few (`BackupHistory`).
nonisolated protocol CloudBackupStore: Sendable {
    /// Saves `data` as the newest backup and into the history.
    func save(_ data: Data, info: CloudBackupInfo) async throws
    func latestInfo() async throws -> CloudBackupInfo?
    func latestData() async throws -> Data?
    /// Newest first, without duplicates of the latest backup.
    func history() async throws -> [CloudBackupEntry]
    /// What record `id` holds now, with its own `createdAt`; `nil` when it's gone.
    func content(for id: String) async throws -> CloudBackupContent?
}

/// The record-level operations `BackupSaver` needs; `CloudKitBackupStore` does them in CloudKit.
nonisolated protocol BackupRecordDatabase: Sendable {
    /// Every record that exists and is readable, by record name.
    func metadata() async throws -> [String: CloudBackupInfo]
    /// Throws `BackupError.invalidContent` when the record or its file is unreadable.
    func content(for name: String) async throws -> CloudBackupContent?
    /// Saves one record and throws if it wasn't saved.
    func write(_ data: Data, info: CloudBackupInfo, as name: String) async throws
}

/// The save order: the default zone isn't atomic across records, so each step is its own write and the
/// next one starts only after the previous succeeded. A failure midway never leaves `latest-backup`
/// pointing at a backup that isn't in a slot, or an old latest backup unsaved.
nonisolated enum BackupSaver {
    static func save(_ data: Data, info: CloudBackupInfo, to database: some BackupRecordDatabase) async throws {
        // The latest record can change between reading and copying it (another device); retry once.
        for _ in 0..<2 {
            if try await saveOnce(data, info: info, to: database) { return }
        }
        throw CKError(.serverRecordChanged)
    }

    /// `false` when the latest backup changed while it was copied.
    private static func saveOnce(_ data: Data, info: CloudBackupInfo, to database: some BackupRecordDatabase) async throws -> Bool {
        let all = try await database.metadata()
        let slots = all.filter { $0.key != BackupRecordName.latest }
        let latest = all[BackupRecordName.latest]
        let targets = BackupHistory.targets(latest: latest, slots: slots, new: info)

        if let preserved = targets.preservedLatest, let latest {
            let old: CloudBackupContent?
            do {
                old = try await database.content(for: BackupRecordName.latest)
            } catch BackupError.invalidContent {
                // Unreadable (not a network failure): nothing worth keeping, so it can't block backups.
                old = nil
            }
            if let old {
                guard old.info.createdAt == latest.createdAt else { return false }
                try await database.write(old.data, info: old.info, as: preserved)
            }
        }
        try await database.write(data, info: info, as: targets.newBackup)
        try await database.write(data, info: info, as: BackupRecordName.latest)
        return true
    }
}

/// The user's private CloudKit database (only they can read it; it counts against their iCloud storage).
/// Records have fixed ids (`BackupRecordName`), so no query index is needed, and every one has the same type
/// and fields, so the schema stays as it was. The container is created on first use:
/// UI tests and the unit-test host never touch CloudKit.
nonisolated final class CloudKitBackupStore: CloudBackupStore, BackupRecordDatabase {
    static let containerIdentifier = "iCloud.mikhailromaniuk.Mono"

    private enum Field {
        static let archive = "archive"
        static let createdAt = "createdAt"
        static let blockCount = "blockCount"
        static let expenseCount = "expenseCount"
    }

    private static let metadataKeys: [CKRecord.FieldKey] = [Field.createdAt, Field.blockCount, Field.expenseCount]
    private let recordType = "Backup"

    private var database: CKDatabase {
        CKContainer(identifier: Self.containerIdentifier).privateCloudDatabase
    }

    func save(_ data: Data, info: CloudBackupInfo) async throws {
        try await checkAccount()
        try await BackupSaver.save(data, info: info, to: self)
    }

    func latestInfo() async throws -> CloudBackupInfo? {
        try await checkAccount()
        let records = try await fetchRecords(names: [BackupRecordName.latest], keys: Self.metadataKeys)
        return try records[BackupRecordName.latest].map(Self.info(from:))
    }

    func latestData() async throws -> Data? {
        try await content(for: BackupRecordName.latest)?.data
    }

    func history() async throws -> [CloudBackupEntry] {
        try await checkAccount()
        let entries = try await metadata().map { CloudBackupEntry(id: $0.key, info: $0.value) }
        return BackupHistory.entries(
            latest: entries.first { $0.id == BackupRecordName.latest },
            slots: entries.filter { $0.id != BackupRecordName.latest }
        )
    }

    func metadata() async throws -> [String: CloudBackupInfo] {
        let records = try await fetchRecords(names: BackupRecordName.all, keys: Self.metadataKeys)
        // A damaged record counts as missing, so it can't block backups for good.
        return records.compactMapValues { try? Self.info(from: $0) }
    }

    func content(for name: String) async throws -> CloudBackupContent? {
        guard BackupRecordName.all.contains(name) else { return nil }
        try await checkAccount()
        guard let record = try await fetchRecords(names: [name], keys: nil)[name] else { return nil }
        let info = try Self.info(from: record)
        guard let url = (record[Field.archive] as? CKAsset)?.fileURL else { throw BackupError.invalidContent }
        do {
            return CloudBackupContent(data: try await Self.readFile(at: url), info: info)
        } catch {
            throw BackupError.invalidContent
        }
    }

    func write(_ data: Data, info: CloudBackupInfo, as name: String) async throws {
        // CKAsset uploads from a file; it's deleted right after.
        let file = URL.temporaryDirectory.appending(path: "backup-\(UUID().uuidString).json")
        try data.write(to: file, options: [.atomic, .completeFileProtection])
        defer { try? FileManager.default.removeItem(at: file) }

        let record = CKRecord(recordType: recordType, recordID: Self.recordID(name))
        record[Field.archive] = CKAsset(fileURL: file)
        record[Field.createdAt] = info.createdAt
        record[Field.blockCount] = info.blockCount
        record[Field.expenseCount] = info.expenseCount
        do {
            let (results, _) = try await database.modifyRecords(saving: [record], deleting: [], savePolicy: .allKeys)
            if case .failure(let error) = results[record.recordID] { throw error }
        } catch {
            throw Self.backupError(for: error)
        }
    }

    private static func recordID(_ name: String) -> CKRecord.ID {
        CKRecord.ID(recordName: name)
    }

    private static func info(from record: CKRecord) throws -> CloudBackupInfo {
        guard let createdAt = record[Field.createdAt] as? Date else { throw BackupError.invalidContent }
        return CloudBackupInfo(
            createdAt: createdAt,
            blockCount: record[Field.blockCount] as? Int ?? 0,
            expenseCount: record[Field.expenseCount] as? Int ?? 0
        )
    }

    /// Off the main actor: the archive can be megabytes.
    @concurrent
    private static func readFile(at url: URL) async throws -> Data {
        try Data(contentsOf: url)
    }

    /// One request; missing records (`unknownItem`) are just left out.
    private func fetchRecords(names: [String], keys: [CKRecord.FieldKey]?) async throws -> [String: CKRecord] {
        do {
            let results = try await database.records(for: names.map(Self.recordID), desiredKeys: keys)
            var records: [String: CKRecord] = [:]
            for (id, result) in results {
                do {
                    records[id.recordName] = try result.get()
                } catch CKError.unknownItem {
                    continue
                }
            }
            return records
        } catch {
            throw Self.backupError(for: error)
        }
    }

    private func checkAccount() async throws {
        let status: CKAccountStatus
        do {
            status = try await CKContainer(identifier: Self.containerIdentifier).accountStatus()
        } catch {
            throw Self.backupError(for: error)
        }
        // `.temporarilyUnavailable` (signed in, but iCloud asks to verify the account) also lands here.
        guard status == .available else { throw BackupError.iCloudUnavailable }
    }

    /// CloudKit errors as the `BackupError` Settings shows; unknown ones pass through (generic message).
    static func backupError(for error: any Error) -> any Error {
        guard let error = error as? CKError else { return error }
        switch error.code {
        case .notAuthenticated, .permissionFailure, .managedAccountRestricted, .accountTemporarilyUnavailable:
            return BackupError.iCloudUnavailable
        case .networkUnavailable, .networkFailure, .serviceUnavailable, .requestRateLimited, .zoneBusy:
            return BackupError.offline
        case .quotaExceeded:
            return BackupError.iCloudFull
        // The container or its schema isn't set up for this environment, e.g. the `Backup` record type
        // was never deployed to Production (TestFlight / App Store builds).
        case .badContainer, .badDatabase, .missingEntitlement, .serverRejectedRequest, .invalidArguments:
            return BackupError.iCloudNotSetUp
        case .partialFailure:
            // `batchRequestFailed` only says "another item failed"; the cause is the other error.
            let causes = error.partialErrorsByItemID?.values
            let first = causes?.first { ($0 as? CKError)?.code != .batchRequestFailed } ?? causes?.first
            return first.map(backupError(for:)) ?? error
        default:
            return error
        }
    }
}
