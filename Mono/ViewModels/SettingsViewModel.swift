import Foundation
import Observation

@Observable
final class SettingsViewModel: Identifiable {
    /// Kept in library order (`Currency.allCases`), so the pickers list them the same way.
    private(set) var mainCurrencies: [Currency]
    /// Collapsed shows only the main currencies; expanded adds the rest of the library below them.
    private(set) var showsAllCurrencies = false
    var language: AppLanguage {
        didSet { store.language = language }
    }

    private let store: any SettingsStore

    init(store: any SettingsStore) {
        self.store = store
        self.mainCurrencies = store.mainCurrencies
        self.language = store.language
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
    }
}
