import Foundation
import Observation
import os

@Observable
final class SettingsViewModel: Identifiable {
    /// In the order the user added them; the first is the default currency (`MainCurrencies.primary`).
    private(set) var mainCurrencies: [Currency]
    /// The user's own exchange rates; the others come from the static rates.
    private(set) var exchangeRates: ExchangeRates
    /// Dark mode only: lighter glass cards.
    var usesLighterGlass: Bool {
        didSet { store.usesLighterGlass = usesLighterGlass }
    }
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
    /// The daily backup skipped an upload because iCloud holds much more than this iPhone.
    private(set) var isAutomaticPaused: Bool
    /// Settable for the alert binding; opened by `backUpNow` when this iPhone holds much less than iCloud.
    var showReplaceAlert = false
    private(set) var replaceWarning: ReplaceBackupWarning?
    /// Earlier backups for the "Restore an earlier backup" page, newest first.
    private(set) var backupHistory: [CloudBackupEntry] = []
    private(set) var isLoadingBackupHistory = false
    /// Errors on the history page (an alert on the root would sit behind the pushed page).
    var historyErrorMessage: String?
    /// Settable for the alert binding; open it with `askToRestore(_:)`.
    var showEarlierRestoreAlert = false
    private(set) var earlierRestoreEntry: CloudBackupEntry?
    /// Bumped after a backup succeeds (haptic).
    private(set) var backedUpCount = 0
    /// Bumped after a restore succeeds, so the view closes Settings.
    private(set) var restoredCount = 0

    private let store: any SettingsStore
    private let eraseAllData: () throws -> Void
    private let cloudBackup: (any CloudBackupService)?
    /// Rebuilds the widget after a widget, language or main-currency change (`WidgetSync.scheduleRefresh`).
    private let refreshWidget: () -> Void
    /// Hands saved rates to the app's converter (`AppDependencies.applyExchangeRates`).
    private let applyRates: (ExchangeRates) -> Void
    /// Called after a successful restore, so open screens drop what they cached from the replaced data.
    private let didRestore: () -> Void
    private let staticRates: any CurrencyConverter = StaticRatesConverter()

    init(
        store: any SettingsStore,
        refreshWidget: @escaping () -> Void = {},
        applyRates: @escaping (ExchangeRates) -> Void = { _ in },
        eraseAllData: @escaping () throws -> Void = {},
        didRestore: @escaping () -> Void = {},
        cloudBackup: (any CloudBackupService)? = nil
    ) {
        self.store = store
        self.eraseAllData = eraseAllData
        self.cloudBackup = cloudBackup
        isAutomaticBackup = store.cloudBackup.isAutomatic
        isAutomaticPaused = store.cloudBackup.isAutomaticPaused
        self.refreshWidget = refreshWidget
        self.applyRates = applyRates
        self.didRestore = didRestore
        mainCurrencies = store.mainCurrencies
        exchangeRates = store.exchangeRates
        usesLighterGlass = store.usesLighterGlass
        language = store.language
        widget = store.widget
    }

    /// Main currencies first (in their own order), then the others in library order.
    var allCurrencies: [Currency] {
        mainCurrencies + Currency.allCases.filter { !mainCurrencies.contains($0) }
    }

    /// The default currency, which every rate is given in.
    var primaryCurrency: Currency {
        MainCurrencies.primary(of: mainCurrencies)
    }

    /// "PLN, USD, EUR" for the Settings row.
    var mainCurrenciesSummary: String {
        mainCurrencies.map(\.rawValue).joined(separator: ", ")
    }

    // MARK: Exchange rates

    /// One unit of `currency` in the primary currency, the user's rate or the static one.
    func rate(for currency: Currency) -> Decimal {
        exchangeRates.rate(from: currency, to: primaryCurrency, fallback: staticRates)
    }

    /// The static rate, shown as the placeholder of an empty field.
    func defaultRate(for currency: Currency) -> Decimal {
        staticRates.rate(from: currency, to: primaryCurrency)
    }

    /// The text of a rate the user set; empty when it uses the static rate.
    func customRateText(for currency: Currency) -> String {
        guard hasCustomRate(currency) else { return "" }
        return RateInput.text(rate(for: currency))
    }

    func hasCustomRate(_ currency: Currency) -> Bool {
        currency != primaryCurrency && exchangeRates.rate(from: currency, to: primaryCurrency, fallback: staticRates)
            != staticRates.rate(from: currency, to: primaryCurrency)
    }

    /// Empty or zero text goes back to the static rate.
    func setRate(_ text: String, for currency: Currency) {
        let rate = RateInput.parse(text)
        let updated = exchangeRates.setting(rate, for: currency, in: primaryCurrency, fallback: staticRates)
        guard updated != exchangeRates else { return }
        exchangeRates = updated
        store.exchangeRates = updated
        applyRates(updated)
    }

    // MARK: Rate drafts (Settings → Currencies, saved with SAVE RATES)

    /// Typed but unsaved rates, sanitised; a missing entry shows the saved rate.
    private(set) var rateDrafts: [Currency: String] = [:]

    /// The field's text: the draft, or the saved custom rate (empty for the built-in one).
    func rateText(for currency: Currency) -> String {
        rateDrafts[currency] ?? customRateText(for: currency)
    }

    func editRate(_ text: String, for currency: Currency) {
        rateDrafts[currency] = RateInput.sanitized(text)
    }

    /// A draft that would change a saved rate.
    var hasRateChanges: Bool {
        rateDrafts.contains { currency, text in isChange(text, for: currency) }
    }

    func saveRates() {
        var updated = exchangeRates
        for (currency, text) in rateDrafts where isChange(text, for: currency) {
            updated = updated.setting(RateInput.parse(text), for: currency, in: primaryCurrency, fallback: staticRates)
        }
        rateDrafts = [:]
        guard updated != exchangeRates else { return }
        exchangeRates = updated
        store.exchangeRates = updated
        applyRates(updated)
    }

    func discardRateDrafts() {
        rateDrafts = [:]
    }

    /// Compared at the field's precision: a rebased rate keeps 8 decimals but shows 6.
    private func isChange(_ text: String, for currency: Currency) -> Bool {
        let scale = ExchangeRates.maxFractionDigits
        let saved = hasCustomRate(currency) ? rate(for: currency).rounded(scale: scale) : nil
        return RateInput.parse(text)?.rounded(scale: scale) != saved
    }

    /// Drafts are typed in the default currency, so a new default drops them.
    private func dropDraftsIfPrimaryChanged(from oldPrimary: Currency) {
        if primaryCurrency != oldPrimary { rateDrafts = [:] }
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
        let oldPrimary = primaryCurrency
        defer { dropDraftsIfPrimaryChanged(from: oldPrimary) }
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

    /// Moves a main currency to `target`'s place (drag to reorder); the one on top becomes the default currency.
    func moveMainCurrency(_ currency: Currency, to target: Currency) {
        guard let from = mainCurrencies.firstIndex(of: currency),
              let to = mainCurrencies.firstIndex(of: target), from != to else { return }
        let oldPrimary = primaryCurrency
        mainCurrencies.remove(at: from)
        mainCurrencies.insert(currency, at: to)
        dropDraftsIfPrimaryChanged(from: oldPrimary)
        store.mainCurrencies = mainCurrencies
        if widget.currency == nil { refreshWidget() }
    }

    var widgetCurrency: Currency {
        get { widget.currency ?? MainCurrencies.primary(of: mainCurrencies) }
        set { widget.currency = newValue }
    }

    var widgetTheme: WidgetSettings.Theme {
        get { widget.theme }
        set { widget.theme = newValue }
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

    /// iCloud's and this iPhone's expense counts, for the "Replace the iCloud backup?" alert.
    struct ReplaceBackupWarning: Equatable {
        var iCloudExpenses: Int
        var localExpenses: Int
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
        isAutomaticPaused = store.cloudBackup.isAutomaticPaused
        do {
            latestCloudBackup = try await cloudBackup.latestBackup()
        } catch {
            Logger.persistence.error("Loading the iCloud backup failed: \(error.logDescription, privacy: .public)")
            if showsErrors { errorMessage = error.userMessage }
        }
    }

    /// Asks first when this iPhone holds much less than iCloud (`showReplaceAlert`).
    func backUpNow(now: Date = .now) async {
        await performBackUp(now: now, force: false)
    }

    /// After the user confirmed the "Replace the iCloud backup?" alert.
    func replaceBackup(now: Date = .now) async {
        await performBackUp(now: now, force: true)
    }

    private func performBackUp(now: Date, force: Bool) async {
        guard let cloudBackup, !cloudBackupState.isBusy else { return }
        cloudBackupState = .backingUp
        defer { cloudBackupState = .idle }
        do {
            switch try await cloudBackup.backUp(now: now, force: force) {
            case .backedUp(let info):
                latestCloudBackup = info
                backedUpCount += 1
            case .needsConfirmation(let latest, let local):
                latestCloudBackup = latest
                replaceWarning = ReplaceBackupWarning(iCloudExpenses: latest.expenseCount, localExpenses: local.expenseCount)
                showReplaceAlert = true
            }
        } catch {
            Logger.persistence.error("iCloud backup failed: \(error.logDescription, privacy: .public)")
            errorMessage = error.userMessage
        }
        isAutomaticPaused = store.cloudBackup.isAutomaticPaused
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
        do {
            try await restoreBackup { try await $0.restoreLatest() }
        } catch {
            Logger.persistence.error("iCloud restore failed: \(error.logDescription, privacy: .public)")
            errorMessage = error.userMessage
        }
    }

    private func restoreBackup(using restore: (any CloudBackupService) async throws -> Int) async throws {
        guard let cloudBackup, !cloudBackupState.isBusy else { return }
        cloudBackupState = .restoring
        defer { cloudBackupState = .idle }
        _ = try await restore(cloudBackup)
        isAutomaticPaused = store.cloudBackup.isAutomaticPaused
        didRestore()
        restoredCount += 1
    }

    // MARK: Earlier backups

    func loadBackupHistory() async {
        guard let cloudBackup, !isLoadingBackupHistory else { return }
        isLoadingBackupHistory = true
        defer { isLoadingBackupHistory = false }
        do {
            backupHistory = try await cloudBackup.backups()
        } catch {
            Logger.persistence.error("Loading the iCloud backup history failed: \(error.logDescription, privacy: .public)")
            historyErrorMessage = error.userMessage
        }
    }

    func askToRestore(_ entry: CloudBackupEntry) {
        earlierRestoreEntry = entry
        showEarlierRestoreAlert = true
    }

    func restoreEarlier() async {
        guard let entry = earlierRestoreEntry else { return }
        do {
            try await restoreBackup { try await $0.restore(entry) }
        } catch {
            Logger.persistence.error("iCloud restore failed: \(error.logDescription, privacy: .public)")
            historyErrorMessage = error.userMessage
            if error as? BackupError == .backupChanged { await loadBackupHistory() }
        }
    }
}
