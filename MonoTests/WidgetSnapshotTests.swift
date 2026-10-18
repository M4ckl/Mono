import Testing
import Foundation
@testable import Mono

struct WidgetSnapshotBuilderTests {

    private let now = date(2026, 3, 10)

    private func block(_ name: String, _ currency: Currency?, _ amounts: [(String, Int)], month: Int = 3) -> WidgetSnapshotBuilder.Block {
        .init(id: UUID(), name: name, currencyCode: currency?.rawValue ?? "XXX", currency: currency,
              entries: amounts.map { SpendingEntry(amount: dec($0.0), date: date(2026, month, $0.1)) })
    }

    private func build(_ blocks: [WidgetSnapshotBuilder.Block], settings: WidgetSettings = .init()) -> WidgetSnapshot {
        WidgetSnapshotBuilder.build(blocks: blocks, settings: settings, currency: .pln, now: now,
                                    calendar: calendar, converter: FixedRateConverter(value: 4))
    }

    @Test func totalSumsThisMonthConvertedAndSkipsUnknownCurrencies() throws {
        let snapshot = build([block("Food", .pln, [("10", 1), ("5", 2)]), block("Trips", .usd, [("2.5", 2)]),
                              block("Old", .pln, [("99", 1)], month: 2), block("Odd", nil, [("7", 1)])])
        let small = try #require(snapshot.small)

        #expect(small.blockName == nil)
        #expect(small.total == 25)
        #expect(small.currency == "PLN")
        var expectedDays = [Decimal](repeating: 0, count: 31)
        expectedDays[0] = 10
        expectedDays[1] = 15
        #expect(small.dailyTotals == expectedDays)
        #expect(small.needs + small.extra + small.wants == small.total)
        #expect(snapshot.blockCount == 4)
        #expect((snapshot.year, snapshot.month) == (2026, 3))
    }

    @Test func singleBlockIsConvertedToTheWidgetCurrency() throws {
        let trips = block("Trips", .usd, [("3", 2)])
        var settings = WidgetSettings()
        settings.medium = .block(trips.id)

        let snapshot = build([block("Food", .pln, [("7", 1)]), trips], settings: settings)
        let medium = try #require(snapshot.medium)

        #expect(medium.blockName == "Trips")
        #expect(medium.currency == "PLN")
        #expect(medium.total == 12)
        #expect(snapshot.small?.blockName == nil)
    }

    @Test func unknownCurrencyBlockShowsItsStoredCodeUnconverted() throws {
        let odd = block("Odd", nil, [("7", 1)])
        var settings = WidgetSettings()
        settings.small = .block(odd.id)

        let small = try #require(build([odd], settings: settings).small)

        #expect(small.currency == "XXX")
        #expect(small.total == 7)
    }

    @Test func partsAddUpToTheTotalAfterRounding() throws {
        let entries = (1...9).map { (["0.37", "1.13", "2.71", "9.99", "0.05", "4.44", "13.37", "0.01", "6.66"][$0 - 1], $0) }
        let snapshot = WidgetSnapshotBuilder.build(
            blocks: [block("Mixed", .usd, entries)], settings: .init(), currency: .pln, now: now,
            calendar: calendar, converter: FixedRateConverter(value: dec("3.3333"))
        )
        let small = try #require(snapshot.small)

        #expect(small.needs + small.extra + small.wants == small.total)
        #expect(small.total == small.total.roundedToCents())
    }

    @Test func passesTheLanguageThrough() {
        let snapshot = WidgetSnapshotBuilder.build(blocks: [], settings: .init(), currency: .pln, language: "uk",
                                                   now: now, calendar: calendar, converter: FixedRateConverter(value: 1))
        #expect(snapshot.languageCode == "uk")
    }

    @Test func leapFebruaryHas29Days() throws {
        let snapshot = WidgetSnapshotBuilder.build(blocks: [block("A", .pln, [])], settings: .init(), currency: .pln,
                                                   now: date(2028, 2, 10), calendar: calendar,
                                                   converter: FixedRateConverter(value: 1))
        #expect(try #require(snapshot.small).dailyTotals.count == 29)
    }

    @Test func largeKeepsAtMostThreeBlocks() {
        let blocks = (0..<5).map { block("B\($0)", .pln, []) }
        var settings = WidgetSettings()
        settings.largeBlockIDs = blocks.map(\.id)
        #expect(build(blocks, settings: settings).large.count == 3)
    }

    @Test func largeShowsChosenBlocksInOrder() {
        let blocks = [block("A", .pln, []), block("B", .pln, []), block("C", .pln, [])]
        var settings = WidgetSettings()
        settings.largeBlockIDs = [blocks[2].id, blocks[0].id]

        #expect(build(blocks, settings: settings).large.map(\.blockName) == ["C", "A"])
        #expect(build(blocks).large.map(\.blockName) == ["A", "B"])
    }

    @Test func noBlocksHasNoPanels() {
        let snapshot = build([])
        #expect(snapshot.small == nil)
        #expect(snapshot.medium == nil)
        #expect(snapshot.large.isEmpty)
        #expect(snapshot.blockCount == 0)
    }
}

struct WidgetSnapshotTests {

    private let snapshot: WidgetSnapshot = {
        let panel = WidgetSnapshot.Panel(blockName: "Food", currency: "PLN", total: 50, needs: 30, extra: 5, wants: 15,
                                         dailyTotals: Array(repeating: 1, count: 28))
        return WidgetSnapshot(year: 2026, month: 2, blockCount: 2, languageCode: "uk", small: panel, medium: nil, large: [panel])
    }()

    @Test func staysTheSameWithinItsMonth() {
        #expect(snapshot.current(at: date(2026, 2, 27), calendar: calendar) == snapshot)
    }

    @Test func startsANewMonthAtZero() throws {
        let next = snapshot.current(at: date(2026, 3, 1), calendar: calendar)
        let small = try #require(next.small)
        #expect((next.year, next.month, small.total, small.needs) == (2026, 3, 0, 0))
        #expect(small.dailyTotals == Array(repeating: 0, count: 31))
        #expect(small.blockName == "Food")
        #expect(next.medium == nil)
        #expect(next.large.count == 1)
        #expect(next.languageCode == "uk")
    }

    @Test func rollsOverTheYear() throws {
        var december = snapshot
        december.month = 12
        let next = december.current(at: date(2027, 1, 3), calendar: calendar)
        #expect((next.year, next.month) == (2027, 1))
        #expect(try #require(next.small).dailyTotals.count == 31)
    }

    @Test func missingOrDamagedFileLoadsAsNil() throws {
        let url = URL.temporaryDirectory.appending(path: "snapshot-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(WidgetSnapshotStore.load(from: url) == nil)
        try Data("not json".utf8).write(to: url)
        #expect(WidgetSnapshotStore.load(from: url) == nil)
    }

    @Test func roundTripsThroughTheFile() throws {
        let url = URL.temporaryDirectory.appending(path: "snapshot-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try WidgetSnapshotStore.save(snapshot, to: url)
        #expect(WidgetSnapshotStore.load(from: url) == snapshot)
    }

    @Test func recognisesTheAddExpenseLink() throws {
        #expect(WidgetSnapshot.isAddExpense(try #require(WidgetSnapshot.addExpenseURL)))
        #expect(!WidgetSnapshot.isAddExpense(try #require(URL(string: "mono://other"))))
    }
}
