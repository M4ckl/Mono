import Foundation
import os

/// Copies the store's files aside before a schema version it wasn't opened with yet migrates them in place,
/// so a failed migration never leaves the user without a copy of their data.
nonisolated enum StoreBackup {
    /// The schema version the store was last opened with.
    private static let versionKey = "storeSchemaVersion"
    private static let opensKey = "storeOpensSinceMigration"
    /// After this many successful opens on the new version the copy has served its purpose and is deleted,
    /// so old financial data doesn't stay on the device for good.
    static let keptForOpens = 3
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

        let folder = backupsFolder(for: storeURL)
            .appending(path: "before-\(currentVersion)", directoryHint: .isDirectory)
        guard !fileManager.fileExists(atPath: folder.path(percentEncoded: false)) else { return nil }

        do {
            try fileManager.createDirectory(at: folder, withIntermediateDirectories: true,
                                            attributes: [.protectionKey: FileProtectionType.complete])
            excludeFromDeviceBackup(backupsFolder(for: storeURL))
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

    static func markOpened(version: String, defaults: UserDefaults = .standard) {
        if defaults.string(forKey: versionKey) != version {
            defaults.set(0, forKey: opensKey)
        }
        defaults.set(version, forKey: versionKey)
    }

    /// Counts a successful open; on the `keptForOpens`-th since the last migration, deletes the backups.
    static func pruneAfterOpen(storeURL: URL, defaults: UserDefaults = .standard, fileManager: FileManager = .default) {
        let opens = defaults.integer(forKey: opensKey) + 1
        guard opens <= keptForOpens else { return }
        defaults.set(opens, forKey: opensKey)
        if opens >= keptForOpens {
            removeAll(storeURL: storeURL, fileManager: fileManager)
        }
    }

    /// Deletes every backup (also Settings → Erase All Data).
    static func removeAll(storeURL: URL, fileManager: FileManager = .default) {
        let folder = backupsFolder(for: storeURL)
        guard fileManager.fileExists(atPath: folder.path(percentEncoded: false)) else { return }
        do {
            try fileManager.removeItem(at: folder)
        } catch {
            Logger.persistence.error("Removing store backups failed: \(error)")
        }
    }

    /// A redundant copy of data the device backup already holds. Only logged on failure: the copy itself is fine.
    private static func excludeFromDeviceBackup(_ folder: URL) {
        var folder = folder
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        do {
            try folder.setResourceValues(values)
        } catch {
            Logger.persistence.error("Excluding store backups from device backup failed: \(error)")
        }
    }

    static func backupsFolder(for storeURL: URL) -> URL {
        storeURL.deletingLastPathComponent().appending(path: "Backups", directoryHint: .isDirectory)
    }
}
