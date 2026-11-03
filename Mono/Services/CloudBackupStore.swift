import CloudKit
import Foundation

/// What Settings shows about the iCloud backup without downloading it.
nonisolated struct CloudBackupInfo: Equatable, Sendable {
    var createdAt: Date
    var blockCount: Int
    var expenseCount: Int
}

/// Where the encoded `BackupArchive` lives. One backup per iCloud account; a new one replaces it.
nonisolated protocol CloudBackupStore: Sendable {
    func save(_ data: Data, info: CloudBackupInfo) async throws
    func latestInfo() async throws -> CloudBackupInfo?
    func latestData() async throws -> Data?
}

/// The user's private CloudKit database (only they can read it; it counts against their iCloud storage).
/// One record with a fixed id, so no query index is needed. The container is created on first use:
/// UI tests and the unit-test host never touch CloudKit.
nonisolated final class CloudKitBackupStore: CloudBackupStore {
    static let containerIdentifier = "iCloud.mikhailromaniuk.Mono"

    private enum Field {
        static let archive = "archive"
        static let createdAt = "createdAt"
        static let blockCount = "blockCount"
        static let expenseCount = "expenseCount"
    }

    private let recordID = CKRecord.ID(recordName: "latest-backup")
    private let recordType = "Backup"

    private var database: CKDatabase {
        CKContainer(identifier: Self.containerIdentifier).privateCloudDatabase
    }

    func save(_ data: Data, info: CloudBackupInfo) async throws {
        try await checkAccount()
        // CKAsset uploads from a file; it's deleted right after.
        let file = URL.temporaryDirectory.appending(path: "backup-\(UUID().uuidString).json")
        try data.write(to: file, options: [.atomic, .completeFileProtection])
        defer { try? FileManager.default.removeItem(at: file) }

        let record = CKRecord(recordType: recordType, recordID: recordID)
        record[Field.archive] = CKAsset(fileURL: file)
        record[Field.createdAt] = info.createdAt
        record[Field.blockCount] = info.blockCount
        record[Field.expenseCount] = info.expenseCount
        do {
            let (results, _) = try await database.modifyRecords(saving: [record], deleting: [], savePolicy: .allKeys)
            if case .failure(let error) = results[recordID] { throw error }
        } catch {
            throw Self.backupError(for: error)
        }
    }

    func latestInfo() async throws -> CloudBackupInfo? {
        guard let record = try await fetch(keys: [Field.createdAt, Field.blockCount, Field.expenseCount]) else { return nil }
        guard let createdAt = record[Field.createdAt] as? Date else { throw BackupError.invalidContent }
        return CloudBackupInfo(
            createdAt: createdAt,
            blockCount: record[Field.blockCount] as? Int ?? 0,
            expenseCount: record[Field.expenseCount] as? Int ?? 0
        )
    }

    func latestData() async throws -> Data? {
        guard let record = try await fetch(keys: nil) else { return nil }
        guard let url = (record[Field.archive] as? CKAsset)?.fileURL else { throw BackupError.invalidContent }
        return try Data(contentsOf: url)
    }

    /// `nil` when there's no backup yet.
    private func fetch(keys: [CKRecord.FieldKey]?) async throws -> CKRecord? {
        try await checkAccount()
        do {
            let results = try await database.records(for: [recordID], desiredKeys: keys)
            guard let result = results[recordID] else { return nil }
            return try result.get()
        } catch CKError.unknownItem {
            return nil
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
        case .notAuthenticated, .permissionFailure, .managedAccountRestricted:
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
            let first = error.partialErrorsByItemID?.values.first
            return first.map(backupError(for:)) ?? error
        default:
            return error
        }
    }
}
