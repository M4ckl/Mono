import Testing
import Foundation
import SwiftData
@testable import Mono

/// End-to-end user journeys: real view models over in-memory repositories, wired the way the UI does it.
@MainActor
struct UserScenarioTests {

    private let container: ModelContainer
    private let context: ModelContext
    private let store = FakeSettingsStore()
    private let converter = UserRatesConverter(rates: ExchangeRates(base: .pln))
    private let blocks: SwiftDataBlockRepository
    private let expenses: SwiftDataExpenseRepository

    init() throws {
        container = try makeContainer()
        context = container.mainContext
        blocks = SwiftDataBlockRepository(context: context)
        expenses = SwiftDataExpenseRepository(context: context, converter: converter)
    }

    private func makeSettings() -> SettingsViewModel {
        SettingsViewModel(
            store: store,
            applyRates: { [converter] in converter.update($0) },
            eraseAllData: { [blocks] in try blocks.deleteAll() }
        )
    }

    private func makeMain() -> MonoMainViewModel {
        MonoMainViewModel(
            blocks: blocks, expenses: expenses,
            defaultCurrency: { [store] in store.defaultCurrency },
            mainCurrencies: { [store] in store.mainCurrencies }
        )
    }

    private func allBlocks() throws -> [SpendingBlock] {
        try context.fetch(FetchDescriptor<SpendingBlock>(sortBy: SpendingBlock.displayOrder))
    }

    private func enter(_ main: MonoMainViewModel, _ amount: String, _ currency: Currency, name: String = "") throws {
        let list = try allBlocks()
        main.syncSelection(list)
        main.currency = currency
        main.amountString = amount
        main.expenseName = name
        #expect(main.addExpense(in: list))
    }

    // MARK: First launch and entry

    @Test func firstLaunchCreateBlockThenAddExpenses() throws {
        let main = makeMain()
        #expect(try allBlocks().isEmpty)
        #expect(!main.canSave)

        main.createBlockViewModel.name = "  Food "
        #expect(main.createBlockViewModel.selectedCurrency == .pln)
        #expect(main.createBlockViewModel.create())

        let food = try #require(try allBlocks().first)
        #expect(food.name == "Food")
        #expect(food.currencyCode == .pln)

        try enter(main, "12,5", .pln, name: "Lunch")
        try enter(main, "2", .usd)

        // Default static rate: 1 USD = 4 PLN.
        let amounts = food.transactions.map(\.amount).sorted()
        #expect(amounts == [dec("8"), dec("12.5")])
        #expect(main.amountString.isEmpty && main.expenseName.isEmpty)
        #expect(main.savedCount == 2)
        #expect(main.currency == .usd)
    }

    @Test func duplicateBlockNameAsksBeforeCreating() throws {
        let create = CreateBlockViewModel(repository: blocks)
        create.name = "Food"
        #expect(create.create())
        create.name = "food"
        #expect(!create.create())
        #expect(create.showDuplicateAlert)
        #expect(try allBlocks().count == 1)
        #expect(create.create(allowingDuplicate: true))
        #expect(try allBlocks().count == 2)
    }

    @Test(arguments: ["", "0", "0.00", "abc", "."])
    func invalidAmountsCannotBeSaved(input: String) throws {
        let main = makeMain()
        _ = try blocks.create(name: "Food", currency: .pln)
        main.syncSelection(try allBlocks())
        main.amountString = input
        #expect(!main.canSave)
        #expect(!main.addExpense(in: try allBlocks()))
        #expect(try allBlocks()[0].transactions.isEmpty)
    }

    @Test func amountInputIsCleanedWhileTyping() throws {
        let main = makeMain()
        main.syncSelection([try blocks.create(name: "Food", currency: .pln)])
        main.amountString = "007.123"
        #expect(main.amountString == "7.12")
        main.amountString = "1,5"
        #expect(main.canSave)
    }

    @Test func tinyAmountConvertingToZeroCentsIsRejectedAndNothingSaved() throws {
        let main = makeMain()
        let jpy = try blocks.create(name: "Japan", currency: .jpy)
        main.syncSelection([jpy])
        main.currency = .pln
        main.amountString = "0.01"
        // 0.01 PLN to JPY must not silently vanish: either it is stored > 0 or refused with a message.
        let saved = main.addExpense(in: [jpy])
        if saved {
            #expect(jpy.transactions.allSatisfy { $0.amount > 0 })
        } else {
            #expect(main.errorMessage != nil)
            #expect(jpy.transactions.isEmpty)
        }
    }

    // MARK: Exchange rates

    @Test func userRatesChangeConversionOfNewExpenses() throws {
        let settings = makeSettings()
        let main = makeMain()
        _ = try blocks.create(name: "Food", currency: .pln)

        settings.editRate("5", for: .usd)
        #expect(settings.hasRateChanges)
        settings.saveRates()
        #expect(!settings.hasRateChanges)
        #expect(settings.rate(for: .usd) == 5)
        #expect(converter.rate(from: .usd, to: .pln) == 5)

        try enter(main, "2", .usd)
        // Pairs without a user rate keep the static one.
        try enter(main, "1", .eur)

        let amounts = try allBlocks()[0].transactions.map(\.amount).sorted()
        #expect(amounts == [dec("4.3"), dec("10")])
    }

    @Test func resettingARateReturnsToStaticRate() throws {
        let settings = makeSettings()
        settings.editRate("5", for: .usd)
        settings.saveRates()
        settings.setRate("", for: .usd)
        #expect(!settings.hasCustomRate(.usd))
        #expect(converter.rate(from: .usd, to: .pln) == 4)
    }

    @Test func discardedRateDraftsChangeNothing() {
        let settings = makeSettings()
        settings.editRate("9", for: .eur)
        settings.discardRateDrafts()
        #expect(!settings.hasRateChanges)
        #expect(converter.rate(from: .eur, to: .pln) == dec("4.3"))
    }

    // MARK: Main currencies

    @Test func mainCurrenciesStayWithinThreeToFive() {
        let settings = makeSettings()
        #expect(settings.mainCurrencies == [.pln, .usd, .eur])
        #expect(!settings.canToggle(.eur))
        settings.toggle(.eur)
        #expect(settings.mainCurrencies.count == 3)

        settings.toggle(.gbp)
        settings.toggle(.uah)
        #expect(settings.mainCurrencies == [.pln, .usd, .eur, .gbp, .uah])
        #expect(!settings.canToggle(.jpy))
        settings.toggle(.jpy)
        #expect(settings.mainCurrencies.count == 5)

        settings.toggle(.uah)
        #expect(settings.mainCurrencies.count == 4)
        #expect(store.mainCurrencies == settings.mainCurrencies)
    }

    @Test func reorderingMainCurrenciesChangesTheDefaultAndNewBlockCurrency() throws {
        let settings = makeSettings()
        let main = makeMain()

        settings.moveMainCurrency(.eur, to: .pln)
        #expect(settings.primaryCurrency == .eur)
        #expect(store.defaultCurrency == .eur)

        main.createBlockViewModel.name = "Trips"
        #expect(main.createBlockViewModel.create())
        #expect(try allBlocks()[0].currencyCode == .eur)
    }

    /// `MonoMainView` calls `syncCurrency()` when the main currencies change.
    @Test func inlineCreateFormFollowsANewDefaultCurrency() throws {
        let settings = makeSettings()
        let main = makeMain()
        #expect(main.createBlockViewModel.selectedCurrency == .pln)

        settings.moveMainCurrency(.eur, to: .pln)
        main.syncCurrency()

        #expect(main.createBlockViewModel.selectedCurrency == .eur)
    }

    @Test func inlineCreateFormKeepsACurrencyTheUserPicked() throws {
        let settings = makeSettings()
        let main = makeMain()
        main.createBlockViewModel.selectedCurrency = .usd

        settings.moveMainCurrency(.eur, to: .pln)
        main.syncCurrency()

        #expect(main.createBlockViewModel.selectedCurrency == .usd)
    }

    @Test func removingTheEntryCurrencyFallsBackToDefault() {
        let settings = makeSettings()
        let main = makeMain()
        settings.toggle(.gbp)
        main.currency = .gbp
        main.syncCurrency()
        #expect(main.currency == .gbp)

        settings.toggle(.gbp)
        main.syncCurrency()
        #expect(main.currency == .pln)
    }

    @Test func blockInNonMainCurrencyStartsEntryInThePrimary() throws {
        let main = makeMain()
        let jp = try blocks.create(name: "Japan", currency: .jpy)
        main.selectBlock(jp)
        #expect(main.currency == .pln)
    }

    @Test func changingPrimaryRebasesSavedRatesKeepingTheirValue() {
        let settings = makeSettings()
        settings.editRate("5", for: .usd)
        settings.saveRates()
        settings.moveMainCurrency(.usd, to: .pln)
        #expect(settings.primaryCurrency == .usd)
        // 1 PLN = 0.2 USD stays true after rebasing.
        #expect(converter.rate(from: .pln, to: .usd) == dec("0.2"))
        #expect(settings.rate(for: .pln) == dec("0.2"))
    }

    // MARK: Blocks, trends, editing

    @Test func fullLifecycleBlocksTrendsEditReorderDeleteErase() throws {
        let main = makeMain()
        let food = try blocks.create(name: "Food", currency: .pln)
        let travel = try blocks.create(name: "Travel", currency: .usd)

        try enter(main, "10", .pln)          // Food 10
        main.selectBlock(food)
        try enter(main, "30", .pln)          // Food 40
        main.selectBlock(travel)
        try enter(main, "100", .pln)         // Travel: 100 PLN -> 25 USD (0.25)
        #expect(travel.transactions.map(\.amount) == [25])

        // Trends: current month totals match, needs + extra + wants == total.
        let trends = TrendsViewModel(converter: converter)
        let summary = trends.summary(for: food)
        #expect(summary.total == 40)
        let analysis = summary.analysis
        #expect(analysis.needs + analysis.extra + analysis.wants == summary.total)
        #expect(trends.summary(for: travel).total == 25)
        #expect(trends.days(for: food).reduce(0) { $0 + $1.amount } == 40)

        // Edit: rename + change currency PLN -> EUR with a ratio of 0.25.
        let blocksVM = BlocksViewModel(repository: blocks, expenses: expenses, converter: converter)
        blocksVM.syncBlocks(try allBlocks())
        blocksVM.edit(food)
        let editor = try #require(blocksVM.editor)
        editor.newName = "Groceries"
        editor.newCurrency = .eur
        editor.exchangeRateString = "0.25"
        #expect(editor.hasChanges && editor.isValid)
        #expect(editor.saveChanges())
        #expect(food.name == "Groceries")
        #expect(food.currencyCode == .eur)
        #expect(food.transactions.map(\.amount).sorted() == [dec("2.5"), dec("7.5")])

        // Delete one transaction through the shared history.
        let oldest = try #require(editor.history.transactions.first { $0.amount == dec("2.5") })
        #expect(editor.history.delete(oldest))
        #expect(food.transactions.map(\.amount) == [dec("7.5")])

        // Reorder: move Travel above Groceries.
        blocksVM.syncBlocks(try allBlocks())
        blocksVM.move(travel, by: -1)
        #expect(try allBlocks().map(\.name) == ["Travel", "Groceries"])

        // Delete a block: its expenses go too.
        blocksVM.deleteBlock(travel)
        #expect(try allBlocks().map(\.name) == ["Groceries"])
        #expect(try context.fetch(FetchDescriptor<ExpenseTransaction>()).count == 1)

        // Erase all data.
        let settings = makeSettings()
        settings.eraseAll()
        #expect(settings.erasedCount == 1)
        #expect(try allBlocks().isEmpty)
        #expect(try context.fetch(FetchDescriptor<ExpenseTransaction>()).isEmpty)
    }

    @Test func renameToBlankIsInvalid() throws {
        let food = try blocks.create(name: "Food", currency: .pln)
        let editor = EditBlockViewModel(block: food, repository: blocks, expenses: expenses, converter: converter)
        editor.newName = "   "
        #expect(!editor.isValid)
        #expect(!editor.saveChanges())
        #expect(food.name == "Food")
    }

    @Test func currencyChangeWithoutValidRatioIsRefused() throws {
        let food = try blocks.create(name: "Food", currency: .pln)
        try expenses.add(amount: 10, in: .pln, name: nil, to: food, at: .now)
        let editor = EditBlockViewModel(block: food, repository: blocks, expenses: expenses, converter: converter)
        editor.newCurrency = .usd
        editor.exchangeRateString = "0"
        #expect(!editor.isValid)
        #expect(!editor.saveChanges())
        #expect(food.currencyCode == .pln)
        #expect(food.transactions.map(\.amount) == [10])
    }

    @Test func deletingTheSelectedBlockMovesSelectionToAnother() throws {
        let main = makeMain()
        let first = try blocks.create(name: "A", currency: .pln)
        let second = try blocks.create(name: "B", currency: .eur)
        main.syncSelection([first, second])
        try blocks.delete(first)
        main.syncSelection(try allBlocks())
        #expect(main.selectedBlock(in: try allBlocks())?.name == "B")
        #expect(main.currency == .eur)
    }

    // MARK: Month rollover

    @Test func trendsSeparateMonthsAndRolloverResetsToday() throws {
        let food = try blocks.create(name: "Food", currency: .pln)
        try expenses.add(amount: 10, in: .pln, name: nil, to: food, at: date(2026, 2, 28))
        try expenses.add(amount: 20, in: .pln, name: nil, to: food, at: date(2026, 3, 1))

        let trends = TrendsViewModel(now: date(2026, 3, 10), calendar: calendar, converter: converter)
        #expect(trends.summary(for: food).total == 20)

        trends.select(month: 2, year: 2026)
        #expect(!trends.isCurrentMonth)
        #expect(trends.summary(for: food).total == 10)
        #expect(trends.days(for: food).count == 28)

        // The clock passes into April: the current month empties, March stays selectable.
        trends.refreshToday(date(2026, 4, 1))
        trends.selectCurrentMonth()
        #expect(trends.month == 4)
        #expect(trends.summary(for: food).total == 0)
        trends.select(month: 3, year: 2026)
        #expect(trends.summary(for: food).total == 20)
    }

    // MARK: Widget

    private func widgetBlocks(now: Date) throws -> [WidgetSnapshotBuilder.Block] {
        try allBlocks().map { block in
            WidgetSnapshotBuilder.Block(
                id: block.id, name: block.name, currencyCode: block.currency, currency: block.currencyCode,
                entries: block.transactions.map(\.entry))
        }
    }

    private func snapshot(_ settings: WidgetSettings, currency: Currency, now: Date) throws -> WidgetSnapshot {
        WidgetSnapshotBuilder.build(blocks: try widgetBlocks(now: now), settings: settings, currency: currency,
                                    now: now, calendar: calendar, converter: converter)
    }

    @Test func widgetSettingsDriveTheSnapshot() throws {
        let now = date(2026, 3, 10)
        let food = try blocks.create(name: "Food", currency: .pln)
        let trips = try blocks.create(name: "Trips", currency: .usd)
        let misc = try blocks.create(name: "Misc", currency: .pln)
        try expenses.add(amount: 100, in: .pln, name: nil, to: food, at: date(2026, 3, 2))
        try expenses.add(amount: 10, in: .usd, name: nil, to: trips, at: date(2026, 3, 3))
        try expenses.add(amount: 50, in: .pln, name: nil, to: misc, at: date(2026, 2, 3))

        let settings = makeSettings()
        let ids = try allBlocks().map(\.id)

        // Defaults: total of all blocks in the primary currency, system theme.
        var snap = try snapshot(store.widget, currency: settings.widgetCurrency, now: now)
        #expect(snap.small?.blockName == nil)
        #expect(snap.small?.total == 140)
        #expect(snap.small?.currency == "PLN")
        #expect(snap.appearance == nil)
        #expect(snap.large.count == 2)

        // One block for medium, converted to USD; dark theme; 3 large blocks.
        settings.setWidgetSource(.block(trips.id), for: .medium)
        settings.widgetCurrency = .usd
        settings.widgetTheme = .dark
        settings.toggleLargeBlock(ids[2], among: ids)
        snap = try snapshot(store.widget, currency: settings.widgetCurrency, now: now)
        #expect(snap.medium?.blockName == "Trips")
        #expect(snap.medium?.total == 10)
        #expect(snap.medium?.currency == "USD")
        #expect(snap.small?.total == 35)       // 100 PLN * 0.25 + 10
        #expect(snap.appearance == "dark")
        #expect(snap.large.count == 3)
        #expect(settings.widgetSource(for: .medium, among: ids) == .block(trips.id))

        // The last-month block does not count; deleting the chosen block falls back to the total.
        try blocks.delete(trips)
        let remaining = try allBlocks().map(\.id)
        #expect(settings.widgetSource(for: .medium, among: remaining) == .total)
        snap = try snapshot(store.widget, currency: .usd, now: now)
        #expect(snap.medium?.blockName == nil)
        #expect(snap.blockCount == 2)
    }

    @Test func widgetSnapshotZeroesOnANewMonthAndIsEmptyWithoutBlocks() throws {
        let food = try blocks.create(name: "Food", currency: .pln)
        try expenses.add(amount: 100, in: .pln, name: nil, to: food, at: date(2026, 3, 2))
        let snap = try snapshot(WidgetSettings(), currency: .pln, now: date(2026, 3, 10))
        #expect(snap.small?.total == 100)

        let april = snap.current(at: date(2026, 4, 1), calendar: calendar)
        #expect(april.month == 4)
        #expect(april.small?.total == 0)
        #expect(april.small?.dailyTotals.count == 30)

        try blocks.deleteAll()
        let empty = try snapshot(WidgetSettings(), currency: .pln, now: date(2026, 3, 10))
        #expect(empty.blockCount == 0 && empty.small == nil && empty.large.isEmpty)
    }

    @Test func widgetFollowsUserRates() throws {
        let settings = makeSettings()
        let trips = try blocks.create(name: "Trips", currency: .usd)
        try expenses.add(amount: 10, in: .usd, name: nil, to: trips, at: date(2026, 3, 3))
        settings.editRate("5", for: .usd)
        settings.saveRates()
        let snap = try snapshot(WidgetSettings(), currency: .pln, now: date(2026, 3, 10))
        #expect(snap.small?.total == 50)
    }

    @Test func widgetCurrencyFollowsPrimaryUntilChosen() {
        let settings = makeSettings()
        #expect(settings.widgetCurrency == .pln)
        settings.moveMainCurrency(.usd, to: .pln)
        #expect(settings.widgetCurrency == .usd)
        settings.widgetCurrency = .eur
        settings.moveMainCurrency(.pln, to: .usd)
        #expect(settings.widgetCurrency == .eur)
    }
}
