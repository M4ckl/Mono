import Foundation
import os

/// Copies the store's files aside before a schema version it wasn't opened with yet migrates them in place,
/// so a failed migration never leaves the user without a copy of their data.
nonisolated enum StoreBackup {
    /// The schema version the store was last opened with.
    private static let versionKey = "storeSchemaVersion"
    private static let suffixes = ["", "-wal", "-shm"]

    /// Backs up `storeURL` (and its `-wal` / `-shm`) into `Backups/before-<version>/` next to it when the
    /// store exists and was last opened with another version. Never overwrites an existing backup, so a
    /// retry after a failed migration can't replace the good copy. Returns the backup folder, if one was made.
    /// A failed backup is only logged: refusing to open would lock the user out (e.g. on a full disk).
    @discardableResult
    static func backUpIfNeeded(
        storeURL: URL,
        currentVersion: String,
        defaults: UserDefaults = .standard,
        fileManager: FileManager = .default
    ) -> URL? {
        guard fileManager.fileExists(atPath: storeURL.path(percentEncoded: false)),
              defaults.string(forKey: versionKey) != currentVersion else { return nil }

        let folder = storeURL.deletingLastPathComponent()
            .appending(path: "Backups/before-\(currentVersion)", directoryHint: .isDirectory)
        guard !fileManager.fileExists(atPath: folder.path(percentEncoded: false)) else { return nil }

        do {
            try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
            for suffix in suffixes {
                let source = URL(filePath: storeURL.path(percentEncoded: false) + suffix)
                guard fileManager.fileExists(atPath: source.path(percentEncoded: false)) else { continue }
                try fileManager.copyItem(at: source, to: folder.appending(path: source.lastPathComponent))
            }
            return folder
        } catch {
            Logger.persistence.error("Store backup failed: \(error)")
            try? fileManager.removeItem(at: folder)
            return nil
        }
    }

    /// Records that the store opened (and migrated) with `version`.
    static func markOpened(version: String, defaults: UserDefaults = .standard) {
        defaults.set(version, forKey: versionKey)
    }
}
