import CloudKit
import Foundation
import SwiftData
import Testing
@testable import Mono

@MainActor
struct BackupTests {

    @Test func exportThenRestoreBringsBackBlocksAndHistory() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let blocks = SwiftDataBlockRepository(context: context)
        let expenses = SwiftDataExpenseRepository(context: context, converter: FixedRateConverter(value: 1))
        let food = try blocks.create(name: "Food", currency: .pln)
        let travel = try blocks.create(name: "Travel", currency: .eur)
        try expenses.add(amount: dec("12.34"), in: .pln, name: "Bread", to: food, at: date(2026, 10, 1))
        try expenses.add(amount: dec("0.79"), in: .eur, name: nil, to: travel, at: date(2026, 10, 2))
        let backup = DataBackup(context: context)

        let data = try backup.makeArchive(now: date(2026, 10, 28)).encoded()
        try blocks.deleteAll()
        let restored = try backup.restore(BackupArchive.decode(data))

        #expect(restored == 2)
        let result = try blocksByOrder(context)
        #expect(result.map(\.name) == ["Food", "Travel"])
        #expect(result.map(\.id) == [food.id, travel.id])
        #expect(result[0].transactions.map(\.amount) == [dec("12.34")])
        #expect(result[0].transactions.first?.name == "Bread")
        #expect(result[1].transactions.map(\.amount) == [dec("0.79")])
        #expect(result[1].transactions.first?.date == date(2026, 10, 2))
    }

    @Test func restoreReplacesExistingData() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let blocks = SwiftDataBlockRepository(context: context)
        let backup = DataBackup(context: context)
        let archive = BackupArchive(createdAt: .now, blocks: [
            .init(id: UUID(), name: "Home", currency: "USD", order: 0, createdAt: date(2026, 1, 1), expenses: [])
        ])
        _ = try blocks.create(name: "Old", currency: .pln)

        try backup.restore(archive)

        #expect(try blocksByOrder(context).map(\.name) == ["Home"])
    }

    @Test func rejectsDamagedOrNewerFiles() throws {
        #expect(throws: BackupError.unreadableFile) { try BackupArchive.decode(Data("nope".utf8)) }

        var newer = BackupArchive(createdAt: .now, blocks: [])
        newer.version = BackupArchive.currentVersion + 1
        #expect(throws: BackupError.newerVersion) { try BackupArchive.decode(newer.encoded()) }

        let badCurrency = BackupArchive(createdAt: .now, blocks: [
            .init(id: UUID(), name: "Food", currency: "XXX", order: 0, createdAt: .now, expenses: [])
        ])
        #expect(throws: BackupError.invalidContent) { try BackupArchive.decode(badCurrency.encoded()) }

        let negative = BackupArchive(createdAt: .now, blocks: [
            .init(id: UUID(), name: "Food", currency: "PLN", order: 0, createdAt: .now, expenses: [
                .init(id: UUID(), amount: "-5", name: nil, date: .now, timeZoneID: nil)
            ])
        ])
        #expect(throws: BackupError.invalidContent) { try BackupArchive.decode(negative.encoded()) }
    }

    @Test func backUpThenRestoreGoesThroughTheCloudStore() async throws {
        let container = try makeContainer()
        let context = container.mainContext
        let blocks = SwiftDataBlockRepository(context: context)
        let food = try blocks.create(name: "Food", currency: .pln)
        let settings = FakeSettingsStore()
        let cloud = FakeCloudBackupStore()
        let backup = CloudBackup(data: DataBackup(context: context), store: cloud, settings: settings)

        let result = try await backup.backUp(now: date(2026, 10, 28))
        try blocks.deleteAll()
        try await backup.restoreLatest()

        let info = CloudBackupInfo(createdAt: date(2026, 10, 28), blockCount: 1, expenseCount: 0)
        #expect(result == .backedUp(info))
        #expect(try await backup.latestBackup() == info)
        #expect(settings.cloudBackup.lastBackupAt == date(2026, 10, 28))
        #expect(try blocksByOrder(context).map(\.id) == [food.id])
    }

    /// A fresh install must not replace the user's iCloud backup with nothing.
    @Test func neverBacksUpAnEmptyStore() async throws {
        let container = try makeContainer()
        let cloud = FakeCloudBackupStore()
        let backup = CloudBackup(data: DataBackup(context: container.mainContext), store: cloud, settings: FakeSettingsStore())

        await #expect(throws: BackupError.nothingToBackUp) { try await backup.backUp(now: .now) }
        await #expect(throws: BackupError.noBackup) { try await backup.restoreLatest() }
        #expect(cloud.data == nil)
    }

    /// A restore started while a backup uploads waits for it, so it never reads (or races) a half-done upload.
    @Test func restoreWaitsForARunningBackup() async throws {
        let container = try makeContainer()
        _ = try SwiftDataBlockRepository(context: container.mainContext).create(name: "Food", currency: .pln)
        let cloud = FakeCloudBackupStore()
        cloud.saveDelay = .milliseconds(200)
        let backup = CloudBackup(data: DataBackup(context: container.mainContext), store: cloud, settings: FakeSettingsStore())

        let backedUp = Task { try await backup.backUp(now: date(2026, 10, 28)) }
        while !cloud.isSaving { await Task.yield() }
        let restored = try await backup.restoreLatest()
        _ = try await backedUp.value

        #expect(cloud.events == ["save", "fetch"])
        #expect(restored == 0)
    }

    @Test(arguments: [CKError.Code.badContainer, .badDatabase, .missingEntitlement, .serverRejectedRequest, .invalidArguments])
    func setupErrorsSayICloudBackupIsUnavailable(code: CKError.Code) {
        let error = CloudKitBackupStore.backupError(for: CKError(code))
        #expect(error as? BackupError == .iCloudNotSetUp)
    }

    @Test func automaticBackupRunsOnlyWhenOnAndADayHasPassed() async throws {
        let container = try makeContainer()
        _ = try SwiftDataBlockRepository(context: container.mainContext).create(name: "Food", currency: .pln)
        let settings = FakeSettingsStore()
        let cloud = FakeCloudBackupStore()
        let backup = CloudBackup(data: DataBackup(context: container.mainContext), store: cloud, settings: settings)

        await backup.backUpIfDue(now: date(2026, 10, 28))
        #expect(cloud.saves == 0)

        settings.cloudBackup.isAutomatic = true
        await backup.backUpIfDue(now: date(2026, 10, 28))
        await backup.backUpIfDue(now: date(2026, 10, 28, hour: 20))
        #expect(cloud.saves == 1)

        await backup.backUpIfDue(now: date(2026, 10, 29, hour: 13))
        #expect(cloud.saves == 2)
    }

    @Test func viewModelAsksBeforeRestoringAndClosesAfter() async {
        let service = FakeCloudBackupService()
        service.info = CloudBackupInfo(createdAt: date(2026, 10, 1), blockCount: 2, expenseCount: 5)
        let viewModel = SettingsViewModel(store: FakeSettingsStore(), cloudBackup: service)

        await viewModel.loadCloudBackup()
        await viewModel.askToRestoreBackup()
        #expect(viewModel.showRestoreAlert)
        #expect(service.restores == 0)
        await viewModel.restore()

        #expect(service.restores == 1)
        #expect(viewModel.restoredCount == 1)
        #expect(viewModel.cloudBackupState == .idle)
    }

    @Test func restoreWithoutABackupShowsAnError() async {
        let viewModel = SettingsViewModel(store: FakeSettingsStore(), cloudBackup: FakeCloudBackupService())

        await viewModel.loadCloudBackup()
        await viewModel.askToRestoreBackup()

        #expect(!viewModel.showRestoreAlert)
        #expect(viewModel.errorMessage == BackupError.noBackup.errorDescription)
    }

    @Test func aFailedBackupShowsTheICloudError() async {
        let service = FakeCloudBackupService()
        service.error = BackupError.iCloudUnavailable
        let viewModel = SettingsViewModel(store: FakeSettingsStore(), cloudBackup: service)

        await viewModel.backUpNow()

        #expect(viewModel.backedUpCount == 0)
        #expect(viewModel.errorMessage == BackupError.iCloudUnavailable.errorDescription)
    }

    @Test func automaticToggleWritesThrough() {
        let store = FakeSettingsStore()
        let viewModel = SettingsViewModel(store: store, cloudBackup: FakeCloudBackupService())

        viewModel.isAutomaticBackup = true

        #expect(store.cloudBackup.isAutomatic)
        #expect(SettingsViewModel(store: FakeSettingsStore()).hasCloudBackup == false)
    }
}

/// Keeps what the real store would: the latest record plus history slots, written by `BackupSaver`.
nonisolated final class FakeCloudBackupStore: CloudBackupStore, BackupRecordDatabase, @unchecked Sendable {
    private(set) var records: [String: CloudBackupContent] = [:]
    private(set) var saves = 0
    /// "save" / "fetch" in the order they finished.
    private(set) var events: [String] = []
    /// Record names in the order they were written.
    private(set) var writes: [String] = []
    var saveDelay: Duration = .zero
    /// Writes to these names fail.
    var failingWrites: Set<String> = []
    /// Reading these names throws `invalidContent`.
    var unreadable: Set<String> = []
    /// Runs before each `content(for:)` answers, to change records the way another device would.
    var beforeContent: ((FakeCloudBackupStore, String) -> Void)?

    /// `true` from the start of an upload until it ends.
    private(set) var isSaving = false

    var data: Data? { records[BackupRecordName.latest]?.data }
    var info: CloudBackupInfo? { records[BackupRecordName.latest]?.info }

    /// A record that was already in iCloud, e.g. a latest backup from before the history existed.
    func seed(_ name: String, data: Data = Data("old".utf8), info: CloudBackupInfo) {
        records[name] = CloudBackupContent(data: data, info: info)
    }

    func save(_ data: Data, info: CloudBackupInfo) async throws {
        isSaving = true
        defer { isSaving = false }
        try await Task.sleep(for: saveDelay)
        try await BackupSaver.save(data, info: info, to: self)
        saves += 1
        events.append("save")
    }

    func metadata() async throws -> [String: CloudBackupInfo] { records.mapValues(\.info) }

    func write(_ data: Data, info: CloudBackupInfo, as name: String) async throws {
        if failingWrites.contains(name) { throw BackupError.offline }
        records[name] = CloudBackupContent(data: data, info: info)
        writes.append(name)
    }

    func latestInfo() async throws -> CloudBackupInfo? { info }

    func latestData() async throws -> Data? {
        try await content(for: BackupRecordName.latest)?.data
    }

    func history() async throws -> [CloudBackupEntry] {
        let entries = records.map { CloudBackupEntry(id: $0.key, info: $0.value.info) }
        return BackupHistory.entries(
            latest: entries.first { $0.id == BackupRecordName.latest },
            slots: entries.filter { $0.id != BackupRecordName.latest }
        )
    }

    func content(for id: String) async throws -> CloudBackupContent? {
        events.append("fetch")
        beforeContent?(self, id)
        if unreadable.contains(id) { throw BackupError.invalidContent }
        return records[id]
    }
}

final class FakeCloudBackupService: CloudBackupService {
    var info: CloudBackupInfo?
    var history: [CloudBackupEntry] = []
    var error: (any Error)?
    var restoreError: (any Error)?
    /// When set, a backup that isn't forced answers "needs confirmation" with these.
    var shrinkWarning: (latest: CloudBackupInfo, local: CloudBackupInfo)?
    private(set) var restores = 0
    private(set) var forcedBackUps = 0
    private(set) var restoredEntries: [CloudBackupEntry] = []

    func latestBackup() async throws -> CloudBackupInfo? { info }

    func backups() async throws -> [CloudBackupEntry] {
        if let error { throw error }
        return history
    }

    func backUp(now: Date, force: Bool) async throws -> BackUpResult {
        if let error { throw error }
        if !force, let shrinkWarning { return .needsConfirmation(latest: shrinkWarning.latest, local: shrinkWarning.local) }
        if force { forcedBackUps += 1 }
        let info = CloudBackupInfo(createdAt: now, blockCount: 1, expenseCount: 0)
        self.info = info
        return .backedUp(info)
    }

    func restoreLatest() async throws -> Int {
        if let error { throw error }
        restores += 1
        return 0
    }

    func restore(_ entry: CloudBackupEntry) async throws -> Int {
        if let failure = error ?? restoreError { throw failure }
        restoredEntries.append(entry)
        return 0
    }
}
