import Foundation
import Observation
import os

@Observable
final class SettingsViewModel: Identifiable {
    /// In the order the user added them; the first is the default currency (`MainCurrencies.primary`).
    private(set) var mainCurrencies: [Currency]
    /// Collapsed shows only the main currencies; expanded adds the rest of the library below them.
    private(set) var showsAllCurrencies = false
    var language: AppLanguage {
        didSet {
            store.language = language
            refreshWidget()
        }
    }
    private(set) var widget: WidgetSettings {
        didSet {
            store.widget = widget
            refreshWidget()
        }
    }

    /// Settable for the alert binding; open it with `askToEraseAllData()`.
    var showEraseAlert = false
    var errorMessage: String?
    /// Bumped after Erase All Data succeeds, so the view closes Settings.
    private(set) var erasedCount = 0

    /// The file to save; set by `exportBackup()`, which opens the exporter.
    private(set) var exportedBackup: Data?
    var showBackupExporter = false
    /// Settable for the file importer binding; open it with `askToRestoreBackup()`.
    var showBackupImporter = false
    /// Settable for the alert binding; set after a backup file was read and checked.
    var showRestoreAlert = false
    private(set) var pendingRestore: BackupArchive?
    /// Bumped after a restore succeeds, so the view closes Settings.
    private(set) var restoredCount = 0

    private let store: any SettingsStore
    private let eraseAllData: () throws -> Void
    private let makeBackup: () throws -> BackupArchive
    private let restoreBackup: (BackupArchive) throws -> Void
    /// Rebuilds the widget after a widget, language or main-currency change (`WidgetSync.scheduleRefresh`).
    private let refreshWidget: () -> Void

    init(
        store: any SettingsStore,
        refreshWidget: @escaping () -> Void = {},
        eraseAllData: @escaping () throws -> Void = {},
        makeBackup: @escaping () throws -> BackupArchive = { BackupArchive(createdAt: .now, blocks: []) },
        restoreBackup: @escaping (BackupArchive) throws -> Void = { _ in }
    ) {
        self.store = store
        self.eraseAllData = eraseAllData
        self.makeBackup = makeBackup
        self.restoreBackup = restoreBackup
        self.refreshWidget = refreshWidget
        self.mainCurrencies = store.mainCurrencies
        self.language = store.language
        self.widget = store.widget
    }

    /// Main currencies first (in their own order), then (when expanded) the others in library order.
    var visibleCurrencies: [Currency] {
        guard showsAllCurrencies else { return mainCurrencies }
        return mainCurrencies + Currency.allCases.filter { !mainCurrencies.contains($0) }
    }

    func toggleShowsAllCurrencies() {
        showsAllCurrencies.toggle()
    }

    func isSelected(_ currency: Currency) -> Bool {
        mainCurrencies.contains(currency)
    }

    /// A selected currency can be removed while more than the minimum are left; one more can be
    /// added while under the maximum.
    func canToggle(_ currency: Currency) -> Bool {
        isSelected(currency)
            ? mainCurrencies.count > MainCurrencies.allowedCount.lowerBound
            : mainCurrencies.count < MainCurrencies.allowedCount.upperBound
    }

    func toggle(_ currency: Currency) {
        guard canToggle(currency) else { return }
        if isSelected(currency) {
            mainCurrencies.removeAll { $0 == currency }
        } else {
            // At the end: the first one is the default currency, so adding must not move it.
            mainCurrencies.append(currency)
        }
        store.mainCurrencies = mainCurrencies
        // The widget's default currency follows the first main currency.
        if widget.currency == nil { refreshWidget() }
    }

    var widgetCurrency: Currency {
        get { widget.currency ?? MainCurrencies.primary(of: mainCurrencies) }
        set { widget.currency = newValue }
    }

    /// The checked row for `size`; a deleted block shows as "All blocks".
    func widgetSource(for size: WidgetSettings.Size, among blockIDs: [UUID]) -> WidgetSettings.Source {
        widget.resolvedSource(for: size, among: blockIDs)
    }

    func setWidgetSource(_ source: WidgetSettings.Source, for size: WidgetSettings.Size) {
        widget.setSource(source, for: size)
    }

    func isInLargeWidget(_ blockID: UUID, among blockIDs: [UUID]) -> Bool {
        widget.largeBlocks(among: blockIDs).contains(blockID)
    }

    /// Keeps 2–3 blocks (fewer only when fewer exist).
    func canToggleLargeBlock(_ blockID: UUID, among blockIDs: [UUID]) -> Bool {
        let chosen = widget.largeBlocks(among: blockIDs)
        return chosen.contains(blockID)
            ? chosen.count > min(WidgetSettings.largeBlockCount.lowerBound, blockIDs.count)
            : chosen.count < WidgetSettings.largeBlockCount.upperBound
    }

    func toggleLargeBlock(_ blockID: UUID, among blockIDs: [UUID]) {
        guard canToggleLargeBlock(blockID, among: blockIDs) else { return }
        var chosen = widget.largeBlocks(among: blockIDs)
        if let index = chosen.firstIndex(of: blockID) {
            chosen.remove(at: index)
        } else {
            chosen.append(blockID)
        }
        widget.largeBlockIDs = chosen
    }

    func askToEraseAllData() {
        showEraseAlert = true
    }

    func eraseAll() {
        do {
            try eraseAllData()
        } catch {
            Logger.persistence.error("Erase all data failed: \(error)")
            errorMessage = error.userMessage
            return
        }
        erasedCount += 1
    }

    // MARK: Backup

    var backupFileName: String {
        BackupArchive.fileName(on: .now)
    }

    func exportBackup() {
        do {
            exportedBackup = try makeBackup().encoded()
            showBackupExporter = true
        } catch {
            Logger.persistence.error("Backup export failed: \(error)")
            errorMessage = error.userMessage
        }
    }

    func finishExport(_ result: Result<URL, any Error>) {
        exportedBackup = nil
        if case .failure(let error) = result {
            Logger.persistence.error("Backup save failed: \(error)")
            errorMessage = String(localized: "Mono couldn't save the backup file. Please try again.")
        }
    }

    func askToRestoreBackup() {
        showBackupImporter = true
    }

    /// Reads and checks the picked file, then asks before replacing everything.
    func backupPicked(_ result: Result<URL, any Error>) {
        do {
            let url = try result.get()
            let isScoped = url.startAccessingSecurityScopedResource()
            defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            guard size <= BackupArchive.maxFileSize else { throw BackupError.unreadableFile }
            pendingRestore = try BackupArchive.decode(Data(contentsOf: url))
            showRestoreAlert = true
        } catch {
            Logger.persistence.error("Backup read failed: \(error)")
            errorMessage = (error as? BackupError)?.errorDescription ?? BackupError.unreadableFile.errorDescription
        }
    }

    func cancelRestore() {
        pendingRestore = nil
    }

    func restore() {
        guard let archive = pendingRestore else { return }
        pendingRestore = nil
        do {
            try restoreBackup(archive)
        } catch {
            Logger.persistence.error("Backup restore failed: \(error)")
            errorMessage = error.userMessage
            return
        }
        restoredCount += 1
    }
}
