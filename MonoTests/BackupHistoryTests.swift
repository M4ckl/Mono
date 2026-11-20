import Foundation
import SwiftData
import CloudKit
import Testing
@testable import Mono

private extension CloudBackupInfo {
    func withMinutes(_ minutes: Int) -> CloudBackupInfo {
        var copy = self
        copy.createdAt = createdAt.addingTimeInterval(Double(minutes) * 60)
        return copy
    }
}

struct BackupHistoryRulesTests {

    private func slot(_ index: Int) -> String { BackupRecordName.slot(index) }

    @Test func choosesTheFirstMissingSlot() {
        #expect(BackupHistory.chooseSlots(1, existing: [:]) == [slot(0)])
        #expect(BackupHistory.chooseSlots(1, existing: [slot(0): date(2026, 1, 1)]) == [slot(1)])
        // A gap is filled before any slot is replaced.
        let gap = [slot(0): date(2026, 1, 1), slot(1): date(2026, 1, 2), slot(3): date(2026, 1, 3), slot(4): date(2026, 1, 4)]
        #expect(BackupHistory.chooseSlots(1, existing: gap) == [slot(2)])
    }

    @Test func replacesTheOldestWhenAllSlotsAreFull() {
        let full = [slot(0): date(2026, 1, 5), slot(1): date(2026, 1, 2), slot(2): date(2026, 1, 9), slot(3): date(2026, 1, 3), slot(4): date(2026, 1, 7)]
        #expect(BackupHistory.chooseSlots(1, existing: full) == [slot(1)])
        #expect(BackupHistory.chooseSlots(2, existing: full) == [slot(1), slot(3)])
    }

    private func info(_ day: Int, hour: Int = 12, blocks: Int = 1, expenses: Int = 0) -> CloudBackupInfo {
        CloudBackupInfo(createdAt: date(2026, 1, day, hour: hour), blockCount: blocks, expenseCount: expenses)
    }

    @Test func copiesALatestBackupNoSlotHoldsAndKeepsTheOthers() {
        let old = info(1)
        let migration = BackupHistory.targets(latest: old, slots: [:], new: info(2))
        #expect(migration == .init(preservedLatest: slot(0), newBackup: slot(1)))

        let held = BackupHistory.targets(latest: old, slots: [slot(0): old], new: info(2))
        #expect(held == .init(preservedLatest: nil, newBackup: slot(1)))

        let first = BackupHistory.targets(latest: nil, slots: [:], new: info(2))
        #expect(first == .init(preservedLatest: nil, newBackup: slot(0)))
    }

    @Test func aRepeatWithinAnHourRefreshesTheNewestSlot() {
        let slots = [slot(0): info(1, hour: 9, expenses: 3), slot(1): info(2, hour: 10, expenses: 5), slot(2): info(1, hour: 1, expenses: 1)]
        let latest = info(2, hour: 10, expenses: 5)

        let repeated = BackupHistory.targets(latest: latest, slots: slots, new: info(2, hour: 10, expenses: 5).withMinutes(30))
        #expect(repeated.newBackup == slot(1))
        #expect(repeated.preservedLatest == nil)

        // An hour later, or with other counts, it rotates into a free slot.
        let later = BackupHistory.targets(latest: latest, slots: slots, new: info(2, hour: 11, expenses: 5))
        #expect(later.newBackup == slot(3))
        let changed = BackupHistory.targets(latest: latest, slots: slots, new: info(2, hour: 10, expenses: 6).withMinutes(10))
        #expect(changed.newBackup == slot(3))
    }

    @Test func neverEvictsTheBiggestSlotForMuchSmallerBackups() {
        // Slot 2 is the oldest and the biggest; a tiny backup must not replace it.
        let full = [
            slot(0): info(5, expenses: 30), slot(1): info(6, expenses: 30), slot(2): info(1, expenses: 200),
            slot(3): info(7, expenses: 30), slot(4): info(8, expenses: 30),
        ]
        let tiny = BackupHistory.targets(latest: info(8, expenses: 30), slots: full, new: info(9, expenses: 2))
        #expect(tiny.newBackup == slot(0))

        // A backup that isn't much smaller rotates as usual.
        let normal = BackupHistory.targets(latest: info(8, expenses: 30), slots: full, new: info(9, expenses: 150))
        #expect(normal.newBackup == slot(2))
    }

    @Test func listsNewestFirstWithoutDuplicatingTheLatest() {
        func entry(_ id: String, _ day: Int) -> CloudBackupEntry {
            CloudBackupEntry(id: id, info: CloudBackupInfo(createdAt: date(2026, 3, day), blockCount: 1, expenseCount: day))
        }
        let latest = entry(BackupRecordName.latest, 9)
        let result = BackupHistory.entries(latest: latest, slots: [entry(slot(0), 4), entry(slot(1), 9), entry(slot(2), 6)])

        #expect(result.map(\.id) == [BackupRecordName.latest, slot(2), slot(0)])
        #expect(BackupHistory.entries(latest: nil, slots: []).isEmpty)
    }

    /// (iCloud expenses, iCloud blocks, local expenses, local blocks, much smaller)
    @Test(arguments: [
        (10, 1, 5, 1, false),   // exactly half is not smaller
        (10, 1, 4, 1, true),
        (9, 1, 0, 1, false),    // under 10 expenses: not protected
        (100, 1, 49, 1, true),
        (100, 1, 50, 1, false),
        (0, 4, 0, 2, false),    // exactly half the blocks
        (0, 4, 0, 1, true),
        (0, 3, 0, 0, false),    // under 4 blocks: not protected
        (20, 5, 20, 2, true),   // blocks alone are enough
        (5, 2, 9, 3, false),
    ])
    func shrinkRuleBoundaries(latestExpenses: Int, latestBlocks: Int, localExpenses: Int, localBlocks: Int, expected: Bool) {
        let latest = CloudBackupInfo(createdAt: date(2026, 1, 1), blockCount: latestBlocks, expenseCount: latestExpenses)
        let local = CloudBackupInfo(createdAt: date(2026, 1, 2), blockCount: localBlocks, expenseCount: localExpenses)
        #expect(BackupShrinkCheck.isMuchSmaller(local, than: latest) == expected)
    }
}

@MainActor
struct CloudBackupHistoryTests {

    @MainActor
    private struct Setup {
        let container: ModelContainer
        let blocks: SwiftDataBlockRepository
        let expenses: SwiftDataExpenseRepository
        let settings = FakeSettingsStore()
        let cloud = FakeCloudBackupStore()
        let backup: CloudBackup

        init() throws {
            container = try makeContainer()
            let context = container.mainContext
            blocks = SwiftDataBlockRepository(context: context)
            expenses = SwiftDataExpenseRepository(context: context, converter: FixedRateConverter(value: 1))
            backup = CloudBackup(data: DataBackup(context: context), store: cloud, settings: settings)
        }

        func addExpenses(_ count: Int, to block: SpendingBlock) throws {
            for _ in 0..<count {
                try expenses.add(amount: dec("1"), in: .pln, name: nil, to: block, at: date(2026, 10, 1))
            }
        }
    }

    @Test func keepsTheLastFiveBackupsAndTheNewestAsLatest() async throws {
        let setup = try Setup()
        _ = try setup.blocks.create(name: "Food", currency: .pln)

        for day in 1...7 {
            _ = try await setup.backup.backUp(now: date(2026, 10, day))
        }

        let history = try await setup.backup.backups()
        #expect(history.count == 5)
        #expect(history.map(\.info.createdAt) == (3...7).reversed().map { date(2026, 10, $0) })
        #expect(setup.cloud.info?.createdAt == date(2026, 10, 7))
        #expect(setup.cloud.records.keys.sorted() == BackupRecordName.all.sorted())
    }

    /// A backup made before the history existed survives the first new one.
    @Test func firstBackupKeepsAnExistingLatestInTheHistory() async throws {
        let setup = try Setup()
        _ = try setup.blocks.create(name: "Food", currency: .pln)
        let old = CloudBackupInfo(createdAt: date(2026, 9, 1), blockCount: 1, expenseCount: 0)
        setup.cloud.seed(BackupRecordName.latest, data: Data("old".utf8), info: old)

        _ = try await setup.backup.backUp(now: date(2026, 10, 1))

        let history = try await setup.backup.backups()
        #expect(history.map(\.info.createdAt) == [date(2026, 10, 1), date(2026, 9, 1)])
        let oldEntry = try #require(history.last)
        #expect(try await setup.cloud.content(for: oldEntry.id)?.data == Data("old".utf8))
        #expect(oldEntry.id != BackupRecordName.latest)

        // The next one doesn't copy it again.
        _ = try await setup.backup.backUp(now: date(2026, 10, 2))
        #expect(try await setup.backup.backups().count == 3)
    }

    @Test func automaticBackupPausesInsteadOfShrinkingTheBackup() async throws {
        let setup = try Setup()
        _ = try setup.blocks.create(name: "Food", currency: .pln)
        setup.settings.cloudBackup.isAutomatic = true
        setup.cloud.seed(BackupRecordName.latest, info: CloudBackupInfo(createdAt: date(2026, 9, 1), blockCount: 1, expenseCount: 40))

        await setup.backup.backUpIfDue(now: date(2026, 10, 1))

        #expect(setup.cloud.saves == 0)
        #expect(setup.settings.cloudBackup.isAutomaticPaused)
        #expect(setup.settings.cloudBackup.lastBackupAt == nil)
    }

    @Test func aManualBackupAsksFirstThenUploadsWhenForcedAndClearsThePause() async throws {
        let setup = try Setup()
        _ = try setup.blocks.create(name: "Food", currency: .pln)
        let latest = CloudBackupInfo(createdAt: date(2026, 9, 1), blockCount: 1, expenseCount: 40)
        setup.cloud.seed(BackupRecordName.latest, info: latest)
        setup.settings.cloudBackup.isAutomaticPaused = true

        let asked = try await setup.backup.backUp(now: date(2026, 10, 1))
        #expect(asked == .needsConfirmation(latest: latest, local: CloudBackupInfo(createdAt: date(2026, 10, 1), blockCount: 1, expenseCount: 0)))
        #expect(setup.cloud.saves == 0)
        #expect(setup.settings.cloudBackup.isAutomaticPaused)

        let forced = try await setup.backup.backUp(now: date(2026, 10, 1), force: true)
        #expect(forced == .backedUp(CloudBackupInfo(createdAt: date(2026, 10, 1), blockCount: 1, expenseCount: 0)))
        #expect(setup.cloud.saves == 1)
        #expect(!setup.settings.cloudBackup.isAutomaticPaused)
        // The bigger backup stays in the history.
        #expect(try await setup.backup.backups().map(\.info.expenseCount) == [0, 40])
    }

    @Test func aBackupThatIsNoLongerSmallerUploadsAndClearsThePause() async throws {
        let setup = try Setup()
        let food = try setup.blocks.create(name: "Food", currency: .pln)
        setup.cloud.seed(BackupRecordName.latest, info: CloudBackupInfo(createdAt: date(2026, 9, 1), blockCount: 1, expenseCount: 20))
        setup.settings.cloudBackup.isAutomaticPaused = true
        try setup.addExpenses(12, to: food)

        let result = try await setup.backup.backUp(now: date(2026, 10, 1))

        #expect(result == .backedUp(CloudBackupInfo(createdAt: date(2026, 10, 1), blockCount: 1, expenseCount: 12)))
        #expect(!setup.settings.cloudBackup.isAutomaticPaused)
    }

    @Test func aRestoreClearsThePause() async throws {
        let setup = try Setup()
        _ = try setup.blocks.create(name: "Food", currency: .pln)
        _ = try await setup.backup.backUp(now: date(2026, 10, 1))
        setup.settings.cloudBackup.isAutomaticPaused = true

        _ = try await setup.backup.restoreLatest()

        #expect(!setup.settings.cloudBackup.isAutomaticPaused)
    }

    @Test func restoresAnEarlierBackup() async throws {
        let setup = try Setup()
        let food = try setup.blocks.create(name: "Food", currency: .pln)
        _ = try await setup.backup.backUp(now: date(2026, 10, 1))
        _ = try setup.blocks.create(name: "Travel", currency: .eur)
        _ = try await setup.backup.backUp(now: date(2026, 10, 2))
        setup.settings.cloudBackup.isAutomaticPaused = true

        let earlier = try #require(try await setup.backup.backups().last)
        #expect(earlier.info.blockCount == 1)
        _ = try await setup.backup.restore(earlier)

        #expect(try blocksByOrder(setup.container.mainContext).map(\.id) == [food.id])
        #expect(!setup.settings.cloudBackup.isAutomaticPaused)
    }

    /// The slot was reused after the list loaded: nothing may be restored from it.
    @Test func neverRestoresContentThatDiffersFromTheListedEntry() async throws {
        let setup = try Setup()
        let food = try setup.blocks.create(name: "Food", currency: .pln)
        _ = try await setup.backup.backUp(now: date(2026, 10, 1))
        _ = try await setup.backup.backUp(now: date(2026, 10, 2))
        let listed = try #require(try await setup.backup.backups().last)
        setup.cloud.seed(listed.id, info: CloudBackupInfo(createdAt: date(2026, 10, 9), blockCount: 1, expenseCount: 0))
        _ = try setup.blocks.create(name: "Travel", currency: .eur)

        await #expect(throws: BackupError.backupChanged) { try await setup.backup.restore(listed) }

        #expect(try blocksByOrder(setup.container.mainContext).count == 2)
        #expect(food.name == "Food")
    }

    @Test func restoringAMissingEntryFails() async throws {
        let setup = try Setup()
        let missing = CloudBackupEntry(id: BackupRecordName.slot(3), info: CloudBackupInfo(createdAt: .now, blockCount: 1, expenseCount: 0))

        await #expect(throws: BackupError.noBackup) { try await setup.backup.restore(missing) }
    }
}

@MainActor
struct SettingsBackupSafetyTests {

    @Test func backUpNowAsksBeforeReplacingABiggerBackup() async {
        let service = FakeCloudBackupService()
        let latest = CloudBackupInfo(createdAt: date(2026, 9, 1), blockCount: 3, expenseCount: 40)
        service.shrinkWarning = (latest, CloudBackupInfo(createdAt: date(2026, 10, 1), blockCount: 1, expenseCount: 3))
        let viewModel = SettingsViewModel(store: FakeSettingsStore(), cloudBackup: service)

        await viewModel.backUpNow()

        #expect(viewModel.showReplaceAlert)
        #expect(viewModel.replaceWarning == .init(iCloudExpenses: 40, localExpenses: 3))
        #expect(viewModel.backedUpCount == 0)

        await viewModel.replaceBackup()

        #expect(service.forcedBackUps == 1)
        #expect(viewModel.backedUpCount == 1)
    }

    @Test func backUpNowUploadsDirectlyWhenNotSmaller() async {
        let service = FakeCloudBackupService()
        let viewModel = SettingsViewModel(store: FakeSettingsStore(), cloudBackup: service)

        await viewModel.backUpNow()

        #expect(!viewModel.showReplaceAlert)
        #expect(viewModel.backedUpCount == 1)
        #expect(service.forcedBackUps == 0)
    }

    @Test func showsThePauseFromTheStoreAndClearsItAfterABackup() async {
        let store = FakeSettingsStore()
        store.cloudBackup.isAutomaticPaused = true
        let viewModel = SettingsViewModel(store: store, cloudBackup: FakeCloudBackupService())
        #expect(viewModel.isAutomaticPaused)

        store.cloudBackup.isAutomaticPaused = false
        await viewModel.backUpNow()

        #expect(!viewModel.isAutomaticPaused)
    }

    @Test func restoresAnEarlierBackupAfterAsking() async {
        let service = FakeCloudBackupService()
        let entry = CloudBackupEntry(id: BackupRecordName.slot(2), info: CloudBackupInfo(createdAt: date(2026, 9, 1), blockCount: 2, expenseCount: 5))
        service.history = [entry]
        let viewModel = SettingsViewModel(store: FakeSettingsStore(), cloudBackup: service)

        await viewModel.loadBackupHistory()
        viewModel.askToRestore(entry)
        #expect(viewModel.backupHistory == [entry])
        #expect(viewModel.showEarlierRestoreAlert)
        #expect(service.restoredEntries.isEmpty)
        await viewModel.restoreEarlier()

        #expect(service.restoredEntries == [entry])
        #expect(viewModel.restoredCount == 1)
    }

    @Test func aChangedBackupReloadsTheHistory() async {
        let service = FakeCloudBackupService()
        let entry = CloudBackupEntry(id: BackupRecordName.slot(1), info: CloudBackupInfo(createdAt: date(2026, 9, 1), blockCount: 1, expenseCount: 1))
        service.history = [entry]
        service.restoreError = BackupError.backupChanged
        let viewModel = SettingsViewModel(store: FakeSettingsStore(), cloudBackup: service)
        viewModel.askToRestore(entry)
        service.history = []

        await viewModel.restoreEarlier()

        #expect(viewModel.historyErrorMessage == BackupError.backupChanged.errorDescription)
        #expect(viewModel.backupHistory.isEmpty)
        #expect(viewModel.restoredCount == 0)
    }

    @Test func historyErrorsGoToTheHistoryPage() async {
        let service = FakeCloudBackupService()
        service.error = BackupError.offline
        let viewModel = SettingsViewModel(store: FakeSettingsStore(), cloudBackup: service)

        await viewModel.loadBackupHistory()

        #expect(viewModel.historyErrorMessage == BackupError.offline.errorDescription)
        #expect(viewModel.errorMessage == nil)
    }
}

@MainActor
struct BackupSaverTests {
    private let old = CloudBackupInfo(createdAt: date(2026, 9, 1), blockCount: 1, expenseCount: 4)
    private let new = CloudBackupInfo(createdAt: date(2026, 10, 1), blockCount: 1, expenseCount: 5)

    private func store(seedingLatest: Bool = true) -> FakeCloudBackupStore {
        let store = FakeCloudBackupStore()
        if seedingLatest { store.seed(BackupRecordName.latest, info: old) }
        return store
    }

    @Test func writesTheOldCopyThenTheNewSlotThenLatest() async throws {
        let store = store()

        try await BackupSaver.save(Data("new".utf8), info: new, to: store)

        #expect(store.writes == [BackupRecordName.slot(0), BackupRecordName.slot(1), BackupRecordName.latest])
        #expect(store.records[BackupRecordName.slot(0)]?.info == old)
        #expect(store.info == new)
    }

    @Test func aFailedOldCopyUploadsNothingElse() async {
        let store = store()
        store.failingWrites = [BackupRecordName.slot(0)]

        await #expect(throws: BackupError.offline) { try await BackupSaver.save(Data("new".utf8), info: new, to: store) }

        #expect(store.writes.isEmpty)
        #expect(store.info == old)
    }

    @Test func aFailedNewSlotLeavesLatestAtTheOldBackup() async {
        let store = store()
        store.failingWrites = [BackupRecordName.slot(1)]

        await #expect(throws: BackupError.offline) { try await BackupSaver.save(Data("new".utf8), info: new, to: store) }

        #expect(store.writes == [BackupRecordName.slot(0)])
        #expect(store.info == old)
    }

    /// Another device replaced the latest backup between reading its metadata and copying it.
    @Test func restartsOnceWhenTheLatestChangedWhileCopying() async throws {
        let store = store()
        let newer = CloudBackupInfo(createdAt: date(2026, 9, 5), blockCount: 1, expenseCount: 9)
        var changed = false
        store.beforeContent = { store, _ in
            guard !changed else { return }
            changed = true
            store.seed(BackupRecordName.latest, data: Data("newer".utf8), info: newer)
        }

        try await BackupSaver.save(Data("new".utf8), info: new, to: store)

        // The copy holds the backup that was there at the second read, not the mismatched one.
        #expect(store.records[BackupRecordName.slot(0)] == CloudBackupContent(data: Data("newer".utf8), info: newer))
        #expect(store.info == new)
    }

    @Test func failsWhenTheLatestKeepsChanging() async {
        let store = store()
        var day = 2
        store.beforeContent = { store, _ in
            day += 1
            store.seed(BackupRecordName.latest, info: CloudBackupInfo(createdAt: date(2026, 9, day), blockCount: 1, expenseCount: 1))
        }

        await #expect(throws: CKError.self) { try await BackupSaver.save(Data("new".utf8), info: new, to: store) }

        #expect(store.writes.isEmpty)
    }

    @Test func anUnreadableLatestDoesNotBlockTheBackup() async throws {
        let store = store()
        store.unreadable = [BackupRecordName.latest]

        try await BackupSaver.save(Data("new".utf8), info: new, to: store)

        #expect(store.info == new)
        #expect(store.writes.last == BackupRecordName.latest)
    }
}

struct CloudKitErrorMappingTests {

    @Test func aTemporarilyUnavailableAccountIsICloudUnavailable() {
        let error = CloudKitBackupStore.backupError(for: CKError(.accountTemporarilyUnavailable))
        #expect(error as? BackupError == .iCloudUnavailable)
    }

    @Test func aPartialFailureShowsTheRealCauseNotTheBatchFailure() {
        let errors: [CKRecord.ID: any Error] = [
            CKRecord.ID(recordName: "a"): CKError(.batchRequestFailed),
            CKRecord.ID(recordName: "b"): CKError(.quotaExceeded),
            CKRecord.ID(recordName: "c"): CKError(.batchRequestFailed),
        ]
        let partial = CKError(.partialFailure, userInfo: [CKPartialErrorsByItemIDKey: errors])

        #expect(CloudKitBackupStore.backupError(for: partial) as? BackupError == .iCloudFull)
    }
}

/// The catalog's plural variations, read from each language's `.lproj` with that language's plural rules.
struct BackupPluralStringTests {

    private func bundle(_ language: String) throws -> Bundle {
        let path = try #require(Bundle(for: CloudBackup.self).path(forResource: language, ofType: "lproj"))
        return try #require(Bundle(path: path))
    }

    private func size(_ blocks: Int, _ expenses: Int, _ language: String) throws -> String {
        String(localized: "\(blocks) blocks · \(expenses) expenses", bundle: try bundle(language), locale: Locale(identifier: language))
    }

    private func message(_ iCloud: Int, _ local: Int, _ language: String) throws -> String {
        String(localized: "iCloud has \(iCloud) expenses, this iPhone has \(local). Earlier backups stay in the backup history.", bundle: try bundle(language), locale: Locale(identifier: language))
    }

    @Test(arguments: [
        ("de", 1, 1, "1 Block · 1 Ausgabe"), ("de", 2, 5, "2 Blöcke · 5 Ausgaben"),
        ("es", 1, 2, "1 bloque · 2 gastos"), ("es", 3, 1, "3 bloques · 1 gasto"),
        ("hi", 1, 2, "1 ब्लॉक · 2 खर्च"),
        ("pl", 1, 1, "1 blok · 1 wydatek"), ("pl", 2, 3, "2 bloki · 3 wydatki"), ("pl", 5, 12, "5 bloków · 12 wydatków"),
        ("ru", 1, 21, "1 блок · 21 расход"), ("ru", 3, 2, "3 блока · 2 расхода"), ("ru", 5, 11, "5 блоков · 11 расходов"),
        ("uk", 1, 21, "1 блок · 21 витрата"), ("uk", 2, 3, "2 блоки · 3 витрати"), ("uk", 7, 11, "7 блоків · 11 витрат"),
    ])
    func backupSizeUsesPluralForms(language: String, blocks: Int, expenses: Int, expected: String) throws {
        #expect(try size(blocks, expenses, language) == expected)
    }

    @Test(arguments: [
        ("pl", 1, "W iCloud: 1 wydatek, na tym iPhonie: 7."), ("pl", 3, "W iCloud: 3 wydatki, na tym iPhonie: 7."),
        ("pl", 12, "W iCloud: 12 wydatków, na tym iPhonie: 7."),
        ("ru", 2, "В iCloud: 2 расхода, на этом iPhone: 7."), ("ru", 25, "В iCloud: 25 расходов, на этом iPhone: 7."),
        ("uk", 5, "В iCloud: 5 витрат, на цьому iPhone: 7."),
        ("de", 1, "iCloud enthält 1 Ausgabe, dieses iPhone 7."), ("de", 4, "iCloud enthält 4 Ausgaben, dieses iPhone 7."),
        ("es", 1, "iCloud tiene 1 gasto, este iPhone tiene 7."), ("en", 1, "iCloud has 1 expense, this iPhone has 7."),
        ("en", 40, "iCloud has 40 expenses, this iPhone has 7."),
    ])
    func replaceMessageUsesPluralForms(language: String, iCloud: Int, prefix: String) throws {
        #expect(try message(iCloud, 7, language).hasPrefix(prefix))
    }
}
