import Foundation
import Observation

@Observable
final class SettingsViewModel: Identifiable {
    /// Kept in library order (`Currency.allCases`), so the pickers list them the same way.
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

    private let store: any SettingsStore
    /// Rebuilds the widget after a widget, language or main-currency change (`WidgetSync.scheduleRefresh`).
    private let refreshWidget: () -> Void

    init(store: any SettingsStore, refreshWidget: @escaping () -> Void = {}) {
        self.store = store
        self.refreshWidget = refreshWidget
        self.mainCurrencies = store.mainCurrencies
        self.language = store.language
        self.widget = store.widget
    }

    /// Main currencies first, then (when expanded) the others, each part in library order.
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
            mainCurrencies = Currency.allCases.filter { $0 == currency || mainCurrencies.contains($0) }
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
}
