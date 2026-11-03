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

    /// `nil` hides iCloud Backup (UI tests).
    var hasCloudBackup: Bool { cloudBackup != nil }
    private(set) var cloudBackupState: CloudBackupState = .idle
    /// The backup in iCloud; `nil` before it's loaded or when there's none.
    private(set) var latestCloudBackup: CloudBackupInfo?
    var isAutomaticBackup: Bool {
        didSet { store.cloudBackup.isAutomatic = isAutomaticBackup }
    }
    /// Settable for the alert binding; open it with `askToRestoreBackup()`.
    var showRestoreAlert = false
    /// Bumped after a backup succeeds (haptic).
    private(set) var backedUpCount = 0
    /// Bumped after a restore succeeds, so the view closes Settings.
    private(set) var restoredCount = 0

    private let store: any SettingsStore
    private let eraseAllData: () throws -> Void
    private let cloudBackup: (any CloudBackupService)?
    /// Rebuilds the widget after a widget, language or main-currency change (`WidgetSync.scheduleRefresh`).
    private let refreshWidget: () -> Void

    init(
        store: any SettingsStore,
        refreshWidget: @escaping () -> Void = {},
        eraseAllData: @escaping () throws -> Void = {},
        cloudBackup: (any CloudBackupService)? = nil
    ) {
        self.store = store
        self.eraseAllData = eraseAllData
        self.cloudBackup = cloudBackup
        self.isAutomaticBackup = store.cloudBackup.isAutomatic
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

    // MARK: iCloud Backup

    enum CloudBackupState: Equatable {
        case idle, loading, backingUp, restoring

        var isBusy: Bool { self != .idle }
    }

    /// When this iPhone last backed up, for when iCloud can't be reached.
    var lastBackupAt: Date? {
        latestCloudBackup?.createdAt ?? store.cloudBackup.lastBackupAt
    }

    /// On open, a failure is only logged (the card falls back to `lastBackupAt`); `showsErrors` is for user actions.
    func loadCloudBackup(showsErrors: Bool = false) async {
        guard let cloudBackup, !cloudBackupState.isBusy else { return }
        cloudBackupState = .loading
        defer { cloudBackupState = .idle }
        do {
            latestCloudBackup = try await cloudBackup.latestBackup()
        } catch {
            Logger.persistence.error("Loading the iCloud backup failed: \(error.logDescription, privacy: .public)")
            if showsErrors { errorMessage = error.userMessage }
        }
    }

    func backUpNow(now: Date = .now) async {
        guard let cloudBackup, !cloudBackupState.isBusy else { return }
        cloudBackupState = .backingUp
        defer { cloudBackupState = .idle }
        do {
            latestCloudBackup = try await cloudBackup.backUp(now: now)
            backedUpCount += 1
        } catch {
            Logger.persistence.error("iCloud backup failed: \(error.logDescription, privacy: .public)")
            errorMessage = error.userMessage
        }
    }

    /// Asks iCloud again when the backup wasn't loaded on open (offline then, or the load failed).
    func askToRestoreBackup() async {
        if latestCloudBackup == nil {
            await loadCloudBackup(showsErrors: true)
            guard errorMessage == nil else { return }
        }
        guard latestCloudBackup != nil else {
            errorMessage = BackupError.noBackup.errorDescription
            return
        }
        showRestoreAlert = true
    }

    func restore() async {
        guard let cloudBackup, !cloudBackupState.isBusy else { return }
        cloudBackupState = .restoring
        defer { cloudBackupState = .idle }
        do {
            try await cloudBackup.restoreLatest()
        } catch {
            Logger.persistence.error("iCloud restore failed: \(error.logDescription, privacy: .public)")
            errorMessage = error.userMessage
            return
        }
        restoredCount += 1
    }
}
