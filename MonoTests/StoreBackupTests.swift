import Testing
import Foundation
@testable import Mono

struct StoreBackupTests {

    /// The space mirrors `Application Support`: `URL.path()` would percent-encode it and miss the store.
    private let folder = URL.temporaryDirectory.appending(path: "Application Support \(UUID().uuidString)")
    private var store: URL { folder.appending(path: "default.store") }
    private let version = "2.0.0"

    private func makeDefaults() throws -> UserDefaults {
        try #require(UserDefaults(suiteName: UUID().uuidString))
    }

    private func writeStore(_ text: String) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(text.utf8).write(to: store)
    }

    @Test func freshInstallHasNothingToBackUp() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let defaults = try makeDefaults()

        #expect(StoreBackup.backUpIfNeeded(storeURL: store, currentVersion: version, defaults: defaults) == nil)
    }

    @Test func copiesTheStoreAndItsWAL() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let defaults = try makeDefaults()
        try writeStore("v1")
        try Data("wal".utf8).write(to: URL(filePath: store.path(percentEncoded: false) + "-wal"))

        let backup = try #require(StoreBackup.backUpIfNeeded(storeURL: store, currentVersion: version, defaults: defaults))

        #expect(try Data(contentsOf: backup.appending(path: "default.store")) == Data("v1".utf8))
        #expect(FileManager.default.fileExists(atPath: backup.appending(path: "default.store-wal").path(percentEncoded: false)))
    }

    /// A retry after a failed migration must not replace the good copy with a half-migrated store.
    @Test func retryKeepsTheFirstCopy() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let defaults = try makeDefaults()
        try writeStore("v1")
        let backup = try #require(StoreBackup.backUpIfNeeded(storeURL: store, currentVersion: version, defaults: defaults))

        try writeStore("broken")

        #expect(StoreBackup.backUpIfNeeded(storeURL: store, currentVersion: version, defaults: defaults) == nil)
        #expect(try Data(contentsOf: backup.appending(path: "default.store")) == Data("v1".utf8))
    }

    @Test func noBackupOnceOpenedWithThisVersion() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let defaults = try makeDefaults()
        try writeStore("v2")

        StoreBackup.markOpened(version: version, defaults: defaults)

        #expect(StoreBackup.backUpIfNeeded(storeURL: store, currentVersion: version, defaults: defaults) == nil)
    }

    @Test func backupsAreDeletedAfterEnoughOpensOnTheNewVersion() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let defaults = try makeDefaults()
        try writeStore("v1")
        _ = try #require(StoreBackup.backUpIfNeeded(storeURL: store, currentVersion: version, defaults: defaults))
        let backups = StoreBackup.backupsFolder(for: store).path(percentEncoded: false)

        StoreBackup.markOpened(version: version, defaults: defaults)
        for _ in 1..<StoreBackup.keptForOpens {
            StoreBackup.pruneAfterOpen(storeURL: store, defaults: defaults)
        }
        #expect(FileManager.default.fileExists(atPath: backups))

        StoreBackup.pruneAfterOpen(storeURL: store, defaults: defaults)
        #expect(!FileManager.default.fileExists(atPath: backups))
        #expect(FileManager.default.fileExists(atPath: store.path(percentEncoded: false)))
    }

    @Test func backupsAreExcludedFromDeviceBackups() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let defaults = try makeDefaults()
        try writeStore("v1")
        _ = try #require(StoreBackup.backUpIfNeeded(storeURL: store, currentVersion: version, defaults: defaults))

        let values = try StoreBackup.backupsFolder(for: store).resourceValues(forKeys: [.isExcludedFromBackupKey])
        #expect(values.isExcludedFromBackup == true)
    }

    @Test func removeAllDeletesOnlyTheBackups() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let defaults = try makeDefaults()
        try writeStore("v1")
        _ = try #require(StoreBackup.backUpIfNeeded(storeURL: store, currentVersion: version, defaults: defaults))

        StoreBackup.removeAll(storeURL: store)

        #expect(!FileManager.default.fileExists(atPath: StoreBackup.backupsFolder(for: store).path(percentEncoded: false)))
        #expect(FileManager.default.fileExists(atPath: store.path(percentEncoded: false)))
    }
}
