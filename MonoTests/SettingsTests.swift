import Testing
import Foundation
import SwiftData
@testable import Mono

final class FakeSettingsStore: SettingsStore {
    var mainCurrencies: [Currency] = MainCurrencies.defaults
    var exchangeRates = ExchangeRates(base: .pln)
    var usesLighterGlass = false
    var language: AppLanguage = .system
    var widget = WidgetSettings()
    var cloudBackup = CloudBackupSettings()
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

    @Test func addsCurrencyAtTheEndKeepingTheDefaultAndSaves() {
        let store = FakeSettingsStore()
        let viewModel = SettingsViewModel(store: store)
        let before = viewModel.mainCurrencies

        viewModel.toggle(.gbp)

        #expect(viewModel.mainCurrencies == before + [.gbp])
        #expect(store.defaultCurrency == before.first)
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

    @Test func listsMainCurrenciesFirstThenTheRest() {
        let viewModel = SettingsViewModel(store: FakeSettingsStore())

        #expect(viewModel.allCurrencies.prefix(3) == ArraySlice(MainCurrencies.defaults))
        #expect(viewModel.allCurrencies.count == Currency.allCases.count)
        #expect(viewModel.mainCurrenciesSummary == "PLN, USD, EUR")
    }

    @Test func movingACurrencyToTheTopMakesItTheDefault() {
        let store = FakeSettingsStore()
        let viewModel = SettingsViewModel(store: store)

        viewModel.moveMainCurrency(.eur, to: .pln)

        #expect(viewModel.mainCurrencies == [.eur, .pln, .usd])
        #expect(viewModel.primaryCurrency == .eur)
        #expect(store.mainCurrencies == [.eur, .pln, .usd])
    }

    @Test func typedRatesAreDraftsUntilSaved() {
        let store = FakeSettingsStore()
        let viewModel = SettingsViewModel(store: store)

        viewModel.editRate("4,5x", for: .usd)

        #expect(viewModel.rateText(for: .usd) == "4,5")
        #expect(viewModel.hasRateChanges)
        #expect(store.exchangeRates.rates.isEmpty)

        viewModel.saveRates()

        #expect(!viewModel.hasRateChanges)
        #expect(store.exchangeRates.rates[.usd] == Decimal(string: "4.5"))
        #expect(viewModel.rateText(for: .usd) == "4.5")
    }

    @Test func newDefaultCurrencyDropsDrafts() {
        let viewModel = SettingsViewModel(store: FakeSettingsStore())
        viewModel.editRate("5", for: .gbp)

        viewModel.moveMainCurrency(.usd, to: .pln)

        #expect(!viewModel.hasRateChanges)
    }

    @Test func savesACustomRateAndAppliesIt() {
        let store = FakeSettingsStore()
        var applied: ExchangeRates?
        let viewModel = SettingsViewModel(store: store, applyRates: { applied = $0 })

        viewModel.setRate("4.5", for: .usd)

        #expect(viewModel.rate(for: .usd) == Decimal(string: "4.5"))
        #expect(viewModel.hasCustomRate(.usd))
        #expect(store.exchangeRates.rates[.usd] == Decimal(string: "4.5"))
        #expect(applied == store.exchangeRates)
    }

    @Test func emptyRateGoesBackToTheStaticRate() {
        let viewModel = SettingsViewModel(store: FakeSettingsStore())
        viewModel.setRate("4.5", for: .usd)

        viewModel.setRate("", for: .usd)

        #expect(!viewModel.hasCustomRate(.usd))
        #expect(viewModel.rate(for: .usd) == viewModel.defaultRate(for: .usd))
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

@MainActor
struct WidgetSettingsViewModelTests {

    private let ids = [UUID(), UUID(), UUID(), UUID()]

    @Test func choosingABlockForASizeSavesAndRefreshesOnce() {
        let store = FakeSettingsStore()
        var refreshes = 0
        let viewModel = SettingsViewModel(store: store) { refreshes += 1 }

        viewModel.setWidgetSource(.block(ids[1]), for: .small)

        #expect(store.widget.small == .block(ids[1]))
        #expect(store.widget.medium == .total)
        #expect(refreshes == 1)
    }

    @Test func deletedBlockShowsAsAllBlocks() {
        let store = FakeSettingsStore()
        store.widget.medium = .block(UUID())
        let viewModel = SettingsViewModel(store: store)
        #expect(viewModel.widgetSource(for: .medium, among: ids) == .total)
    }

    @Test func largeWidgetDefaultsToTheFirstTwoBlocks() {
        let viewModel = SettingsViewModel(store: FakeSettingsStore())
        #expect(viewModel.isInLargeWidget(ids[0], among: ids))
        #expect(viewModel.isInLargeWidget(ids[1], among: ids))
        #expect(!viewModel.isInLargeWidget(ids[2], among: ids))
    }

    @Test func largeWidgetAddsAndRemovesBlocksInOrder() {
        let viewModel = SettingsViewModel(store: FakeSettingsStore())
        viewModel.toggleLargeBlock(ids[2], among: ids)
        viewModel.toggleLargeBlock(ids[0], among: ids)
        #expect(viewModel.widget.largeBlockIDs == [ids[1], ids[2]])
    }

    @Test func currencyFollowsFirstMainCurrencyUntilSet() {
        let store = FakeSettingsStore()
        store.mainCurrencies = [.uah, .usd, .eur]
        let viewModel = SettingsViewModel(store: store)
        #expect(viewModel.widgetCurrency == .uah)

        viewModel.widgetCurrency = .gbp
        #expect(store.widget.currency == .gbp)
        #expect(viewModel.widgetCurrency == .gbp)
    }

    @Test func everyWidgetChangeRefreshesTheWidget() {
        var refreshes = 0
        let viewModel = SettingsViewModel(store: FakeSettingsStore()) { refreshes += 1 }

        viewModel.widgetCurrency = .gbp
        viewModel.toggleLargeBlock(ids[2], among: ids)
        viewModel.language = .polish

        #expect(refreshes == 3)
    }

    @Test func mainCurrencyChangeRefreshesOnlyWhileTheWidgetFollowsIt() {
        var refreshes = 0
        let store = FakeSettingsStore()
        let viewModel = SettingsViewModel(store: store) { refreshes += 1 }

        viewModel.toggle(.gbp)
        #expect(refreshes == 1)

        viewModel.widgetCurrency = .chf
        refreshes = 0
        viewModel.toggle(.gbp)
        #expect(refreshes == 0)
    }

    @Test func largeWidgetCannotGoBelowTwoOrAboveThree() {
        let viewModel = SettingsViewModel(store: FakeSettingsStore())
        viewModel.toggleLargeBlock(ids[0], among: ids)
        #expect(viewModel.isInLargeWidget(ids[0], among: ids))

        viewModel.toggleLargeBlock(ids[2], among: ids)
        viewModel.toggleLargeBlock(ids[3], among: ids)
        #expect(!viewModel.isInLargeWidget(ids[3], among: ids))
    }

    @Test func singleBlockCanStayInTheLargeWidget() {
        let only = [ids[0]]
        let viewModel = SettingsViewModel(store: FakeSettingsStore())
        #expect(!viewModel.canToggleLargeBlock(ids[0], among: only))
        #expect(viewModel.isInLargeWidget(ids[0], among: only))
    }
}

struct WidgetSettingsTests {

    private let ids = [UUID(), UUID(), UUID(), UUID()]

    @Test func largeBlocksDropDeletedAndRepeatedAndTopUpToTwo() {
        let settings = WidgetSettings(largeBlockIDs: [UUID(), ids[2], ids[2]])
        #expect(settings.largeBlocks(among: ids) == [ids[2], ids[0]])
    }

    @Test func largeBlocksKeepAtMostThree() {
        let settings = WidgetSettings(largeBlockIDs: ids.reversed())
        #expect(settings.largeBlocks(among: ids) == [ids[3], ids[2], ids[1]])
    }

    @Test(arguments: [nil, "total", "not-a-uuid", ""])
    func unreadableSourceIsTheTotal(raw: String?) {
        #expect(WidgetSettings.Source(storageValue: raw) == .total)
    }

    @Test func blockSourceRoundTrips() {
        let source = WidgetSettings.Source.block(ids[0])
        #expect(WidgetSettings.Source(storageValue: source.storageValue) == source)
    }

    @Test func setSourceChangesOnlyThatSize() {
        var settings = WidgetSettings()
        settings.setSource(.block(ids[1]), for: .small)
        #expect(settings.small == .block(ids[1]))
        #expect(settings.medium == .total)
    }
}

@MainActor
struct UserDefaultsWidgetSettingsTests {

    private let suite = "WidgetSettingsTests-\(UUID())"

    @Test func roundTripsAndDefaultsToTotals() throws {
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = UserDefaultsSettingsStore(defaults: defaults)
        #expect(store.widget == WidgetSettings())

        let settings = WidgetSettings(small: .block(UUID()), medium: .total, largeBlockIDs: [UUID(), UUID(), UUID()], currency: .chf)
        store.widget = settings
        #expect(store.widget == settings)
    }

    @Test func damagedValuesFallBackSafely() throws {
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let valid = UUID()
        defaults.set("garbage", forKey: AppStorageKeys.widgetSmallSource)
        defaults.set("nope,\(valid.uuidString),", forKey: AppStorageKeys.widgetLargeBlocks)
        defaults.set("XXX", forKey: AppStorageKeys.widgetCurrency)

        let widget = UserDefaultsSettingsStore(defaults: defaults).widget

        #expect(widget.small == .total)
        #expect(widget.largeBlockIDs == [valid])
        #expect(widget.currency == nil)
    }

    @Test func clearingTheCurrencyRemovesIt() throws {
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = UserDefaultsSettingsStore(defaults: defaults)
        store.widget = WidgetSettings(currency: .eur)
        store.widget = WidgetSettings()
        #expect(store.widget.currency == nil)
    }
}

@MainActor
struct EraseAllDataTests {

    @Test func erasingClosesSettingsAfterSuccess() {
        var erased = 0
        let viewModel = SettingsViewModel(store: FakeSettingsStore(), eraseAllData: { erased += 1 })

        viewModel.askToEraseAllData()
        #expect(viewModel.showEraseAlert)
        viewModel.eraseAll()

        #expect(erased == 1)
        #expect(viewModel.erasedCount == 1)
        #expect(viewModel.errorMessage == nil)
    }

    @Test func aFailedEraseShowsAnErrorAndStays() {
        let viewModel = SettingsViewModel(store: FakeSettingsStore(), eraseAllData: { throw TestFailure() })

        viewModel.eraseAll()

        #expect(viewModel.erasedCount == 0)
        #expect(viewModel.errorMessage != nil)
    }

    @Test func eraserDeletesEveryBlockAndTheBackups() throws {
        let container = try makeContainer()
        let blocks = SwiftDataBlockRepository(context: container.mainContext)
        _ = try blocks.create(name: "Food", currency: .pln)
        let folder = URL.temporaryDirectory.appending(path: "erase-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = folder.appending(path: "default.store")
        let backups = StoreBackup.backupsFolder(for: store)
        try FileManager.default.createDirectory(at: backups, withIntermediateDirectories: true)

        try DataEraser(blocks: blocks, storeURL: store).eraseAll()

        #expect(try blocksByOrder(container.mainContext).isEmpty)
        #expect(!FileManager.default.fileExists(atPath: backups.path(percentEncoded: false)))
    }
}
