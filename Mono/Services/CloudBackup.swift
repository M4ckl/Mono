import Foundation
import os

/// What a backup request did.
nonisolated enum BackUpResult: Equatable, Sendable {
    case backedUp(CloudBackupInfo)
    /// Nothing was uploaded: this iPhone holds much less than iCloud, so the user must confirm replacing it.
    case needsConfirmation(latest: CloudBackupInfo, local: CloudBackupInfo)
}

/// Settings → iCloud Backup, as the view model sees it.
protocol CloudBackupService: AnyObject {
    func latestBackup() async throws -> CloudBackupInfo?
    /// The latest backup and the earlier ones, newest first.
    func backups() async throws -> [CloudBackupEntry]
    /// `force` uploads even when this iPhone holds much less than iCloud (the user confirmed).
    @discardableResult
    func backUp(now: Date, force: Bool) async throws -> BackUpResult
    /// Replaces all local data with the iCloud backup. Returns the number of restored expenses.
    @discardableResult
    func restoreLatest() async throws -> Int
    /// Same, for an earlier backup from `backups()`.
    @discardableResult
    func restore(_ entry: CloudBackupEntry) async throws -> Int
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

    func backups() async throws -> [CloudBackupEntry] {
        try await store.history()
    }

    /// Refuses an empty backup, so a fresh install can't replace the user's iCloud data with nothing.
    @discardableResult
    func backUp(now: Date = .now, force: Bool = false) async throws -> BackUpResult {
        try await backUp(now: now, onlyIfDue: false, force: force)
    }

    /// `onlyIfDue` (automatic path) re-checks the interval once it's this backup's turn, so it doesn't
    /// upload again right behind a manual backup that was running.
    private func backUp(now: Date, onlyIfDue: Bool, force: Bool) async throws -> BackUpResult {
        try await serialized { [self] in
            if onlyIfDue, let last = settings.cloudBackup.lastBackupAt, now.timeIntervalSince(last) < Self.automaticInterval {
                throw NotDue()
            }
            // Read once it's this backup's turn, so it never holds data from before a queued restore.
            let archive = try data.makeArchive(now: now)
            guard !archive.blocks.isEmpty else { throw BackupError.nothingToBackUp }
            let info = CloudBackupInfo(createdAt: now, blockCount: archive.blocks.count, expenseCount: archive.expenseCount)
            if !force, let latest = try await currentLatest(), BackupShrinkCheck.isMuchSmaller(info, than: latest) {
                // Automatic: stay paused (and tell Settings) until the user backs up or restores; it re-checks
                // on each activation, so it resumes by itself once this iPhone catches up.
                if onlyIfDue {
                    settings.cloudBackup.isAutomaticPaused = true
                    Logger.persistence.notice("Automatic iCloud backup paused: iCloud holds much more data than this iPhone")
                }
                return .needsConfirmation(latest: latest, local: info)
            }
            let encoded = try await Self.encode(archive)
            try await store.save(encoded, info: info)
            settings.cloudBackup.lastBackupAt = now
            settings.cloudBackup.isAutomaticPaused = false
            return .backedUp(info)
        }
    }

    /// A damaged latest record doesn't block backups; the new one replaces it.
    private func currentLatest() async throws -> CloudBackupInfo? {
        do {
            return try await store.latestInfo()
        } catch BackupError.invalidContent {
            return nil
        }
    }

    func restoreLatest() async throws -> Int {
        try await restore { [store] in try await store.latestData() }
    }

    func restore(_ entry: CloudBackupEntry) async throws -> Int {
        try await restore { [store] in
            guard let content = try await store.content(for: entry.id) else { return nil }
            // The slot may have been reused since the list was loaded: never restore other content.
            guard content.info.createdAt == entry.info.createdAt else { throw BackupError.backupChanged }
            return content.data
        }
    }

    private func restore(_ fetch: @escaping @Sendable () async throws -> Data?) async throws -> Int {
        try await serialized { [self] in
            guard let encoded = try await fetch() else { throw BackupError.noBackup }
            let archive = try await Self.decode(encoded)
            let restored = try data.restore(archive)
            settings.cloudBackup.isAutomaticPaused = false
            return restored
        }
    }

    /// Thrown inside the queue when another backup already made this automatic one unnecessary.
    private struct NotDue: Error {}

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
            _ = try await backUp(now: now, onlyIfDue: true, force: false)
        } catch BackupError.nothingToBackUp {
            return
        } catch is NotDue {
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
