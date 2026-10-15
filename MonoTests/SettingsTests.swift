import Testing
import Foundation
@testable import Mono

final class FakeSettingsStore: SettingsStore {
    var mainCurrencies: [Currency] = MainCurrencies.defaults
    var language: AppLanguage = .system
}

struct MainCurrenciesTests {

    @Test func decodesKnownCodesInOrder() {
        #expect(MainCurrencies.decode("UAH,GBP,JPY") == [.uah, .gbp, .jpy])
    }

    @Test(arguments: [nil, "", "USD,EUR", "USD,EUR,PLN,GBP,UAH,JPY", "USD,USD,EUR", "XXX,USD,EUR"])
    func fallsBackToDefaultsOutsideAllowedCount(raw: String?) {
        #expect(MainCurrencies.decode(raw) == MainCurrencies.defaults)
    }

    @Test func encodeRoundTrips() {
        let currencies: [Currency] = [.chf, .aud, .rub, .byn]
        #expect(MainCurrencies.decode(MainCurrencies.encode(currencies)) == currencies)
    }
}

@MainActor
struct SettingsViewModelTests {

    @Test func addsCurrencyInLibraryOrderAndSaves() {
        let store = FakeSettingsStore()
        let viewModel = SettingsViewModel(store: store)

        viewModel.toggle(.gbp)

        #expect(viewModel.mainCurrencies == [.usd, .eur, .pln, .gbp])
        #expect(store.mainCurrencies == viewModel.mainCurrencies)
    }

    @Test func keepsAtLeastThree() {
        let store = FakeSettingsStore()
        let viewModel = SettingsViewModel(store: store)

        #expect(!viewModel.canToggle(.pln))
        viewModel.toggle(.pln)

        #expect(viewModel.mainCurrencies == MainCurrencies.defaults)
    }

    @Test func allowsAtMostFive() {
        let store = FakeSettingsStore()
        let viewModel = SettingsViewModel(store: store)

        viewModel.toggle(.gbp)
        viewModel.toggle(.uah)
        #expect(!viewModel.canToggle(.jpy))
        viewModel.toggle(.jpy)

        #expect(viewModel.mainCurrencies.count == 5)
        #expect(!viewModel.isSelected(.jpy))
    }

    @Test func collapsedShowsOnlyMainCurrencies() {
        let viewModel = SettingsViewModel(store: FakeSettingsStore())

        #expect(viewModel.visibleCurrencies == MainCurrencies.defaults)
        viewModel.toggleShowsAllCurrencies()
        #expect(viewModel.visibleCurrencies.prefix(3) == ArraySlice(MainCurrencies.defaults))
        #expect(viewModel.visibleCurrencies.count == Currency.allCases.count)
    }

    @Test func savesLanguage() {
        let store = FakeSettingsStore()
        let viewModel = SettingsViewModel(store: store)

        viewModel.language = .ukrainian

        #expect(store.language == .ukrainian)
    }

    @Test func createBlockFormStartsWithFirstMainCurrency() {
        let viewModel = CreateBlockViewModel(repository: FailingBlockRepository(), defaultCurrency: { .uah })
        #expect(viewModel.selectedCurrency == .uah)
    }
}
