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

    @Test func viewModelAsksBeforeRestoringAndClosesAfter() throws {
        let archive = BackupArchive(createdAt: .now, blocks: [])
        let file = URL.temporaryDirectory.appending(path: "backup-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: file) }
        try archive.encoded().write(to: file)
        var restored = 0
        let viewModel = SettingsViewModel(store: FakeSettingsStore(), restoreBackup: { _ in restored += 1 })

        viewModel.backupPicked(.success(file))
        #expect(viewModel.showRestoreAlert)
        #expect(restored == 0)
        viewModel.restore()

        #expect(restored == 1)
        #expect(viewModel.restoredCount == 1)
        #expect(viewModel.pendingRestore == nil)
    }

    @Test func aFailedExportShowsAnError() {
        let viewModel = SettingsViewModel(store: FakeSettingsStore(), makeBackup: { throw TestFailure() })

        viewModel.exportBackup()

        #expect(!viewModel.showBackupExporter)
        #expect(viewModel.errorMessage != nil)
    }
}
