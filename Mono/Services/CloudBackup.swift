import Foundation
import os

/// Settings → iCloud Backup, as the view model sees it.
protocol CloudBackupService: AnyObject {
    func latestBackup() async throws -> CloudBackupInfo?
    @discardableResult
    func backUp(now: Date) async throws -> CloudBackupInfo
    /// Replaces all local data with the iCloud backup. Returns the number of restored expenses.
    @discardableResult
    func restoreLatest() async throws -> Int
}

/// Encodes the local data (`DataBackup`) into a `BackupArchive` and keeps it in iCloud (`CloudBackupStore`).
/// Encoding and decoding run off the main actor; reading and writing the models stays on it.
final class CloudBackup: CloudBackupService {
    /// The automatic backup runs at most once per this interval.
    static let automaticInterval: TimeInterval = 24 * 60 * 60

    private let data: DataBackup
    private let store: any CloudBackupStore
    private let settings: any SettingsStore
    private var isRunning = false
    /// The last queued backup or restore; each new one waits for it. Otherwise a daily backup that read the
    /// data before a restore could finish after it and put the old data back in iCloud.
    private var queue: Task<Void, Never>?

    init(data: DataBackup, store: any CloudBackupStore, settings: any SettingsStore) {
        self.data = data
        self.store = store
        self.settings = settings
    }

    func latestBackup() async throws -> CloudBackupInfo? {
        try await store.latestInfo()
    }

    /// Refuses an empty backup, so a fresh install can't replace the user's iCloud data with nothing.
    @discardableResult
    func backUp(now: Date = .now) async throws -> CloudBackupInfo {
        try await serialized { [self] in
            // Read once it's this backup's turn, so it never holds data from before a queued restore.
            let archive = try data.makeArchive(now: now)
            guard !archive.blocks.isEmpty else { throw BackupError.nothingToBackUp }
            let info = CloudBackupInfo(createdAt: now, blockCount: archive.blocks.count, expenseCount: archive.expenseCount)
            let encoded = try await Self.encode(archive)
            try await store.save(encoded, info: info)
            settings.cloudBackup.lastBackupAt = now
            return info
        }
    }

    func restoreLatest() async throws -> Int {
        try await serialized { [self] in
            guard let encoded = try await store.latestData() else { throw BackupError.noBackup }
            let archive = try await Self.decode(encoded)
            return try data.restore(archive)
        }
    }

    /// Runs `operation` after every earlier backup or restore has finished.
    private func serialized<T: Sendable>(_ operation: @escaping @MainActor () async throws -> T) async throws -> T {
        let previous = queue
        let task = Task { @MainActor in
            await previous?.value
            return try await operation()
        }
        queue = Task { _ = try? await task.value }
        return try await task.value
    }

    /// On activation: backs up when the automatic backup is on, the last one is older than a day, and there's
    /// something to back up. Failures are only logged; the next activation tries again.
    func backUpIfDue(now: Date = .now) async {
        let current = settings.cloudBackup
        guard current.isAutomatic, !isRunning else { return }
        if let last = current.lastBackupAt, now.timeIntervalSince(last) < Self.automaticInterval { return }
        isRunning = true
        defer { isRunning = false }
        do {
            try await backUp(now: now)
        } catch BackupError.nothingToBackUp {
            return
        } catch {
            Logger.persistence.error("Automatic iCloud backup failed: \(error.logDescription, privacy: .public)")
        }
    }

    @concurrent
    nonisolated private static func encode(_ archive: BackupArchive) async throws -> Data {
        try archive.encoded()
    }

    @concurrent
    nonisolated private static func decode(_ data: Data) async throws -> BackupArchive {
        try BackupArchive.decode(data)
    }
}
