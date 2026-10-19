import Testing
import Foundation
import SwiftData
@testable import Mono

@MainActor
struct WidgetSyncTests {

    private let container: ModelContainer
    private let url = URL.temporaryDirectory.appending(path: "widget-sync-\(UUID()).json")
    private let settings = FakeSettingsStore()
    private let reloads = Counter()

    final class Counter {
        var value = 0
    }

    init() throws {
        container = try makeContainer()
    }

    private func makeSync(url: URL?) -> WidgetSync {
        let reloads = reloads
        return WidgetSync(context: container.mainContext, settings: settings, converter: FixedRateConverter(value: 4),
                          snapshotURL: url, calendar: calendar, debounce: .milliseconds(10),
                          reload: { reloads.value += 1 })
    }

    @Test func writesTheSnapshotAndReloadsTheWidget() async throws {
        defer { try? FileManager.default.removeItem(at: url) }
        let food = try SwiftDataBlockRepository(context: container.mainContext).create(name: "Food", currency: .pln)
        try SwiftDataExpenseRepository(context: container.mainContext, converter: FixedRateConverter(value: 4))
            .add(amount: 12, in: .pln, name: nil, to: food, at: date(2026, 3, 2))
        settings.language = .ukrainian
        let sync = makeSync(url: url)

        sync.refresh(now: date(2026, 3, 10))
        await sync.waitForWrites()

        let snapshot = try #require(WidgetSnapshotStore.load(from: url))
        #expect(snapshot.small?.total == 12)
        #expect(snapshot.small?.currency == "PLN")
        #expect(snapshot.languageCode == "uk")
        #expect(reloads.value == 1)
    }

    @Test func skipsTheWriteWhenNothingChanged() async throws {
        defer { try? FileManager.default.removeItem(at: url) }
        let sync = makeSync(url: url)

        sync.refresh(now: date(2026, 3, 10))
        // Wait in between: otherwise the second refresh supersedes the first and the test passes without dedupe.
        await sync.waitForWrites()
        sync.refresh(now: date(2026, 3, 10))
        await sync.waitForWrites()

        #expect(reloads.value == 1)
    }

    @Test func rewritesWhenTheCurrencyChanges() async throws {
        defer { try? FileManager.default.removeItem(at: url) }
        _ = try SwiftDataBlockRepository(context: container.mainContext).create(name: "Food", currency: .pln)
        let sync = makeSync(url: url)

        sync.refresh(now: date(2026, 3, 10))
        await sync.waitForWrites()
        settings.widget.currency = .gbp
        sync.refresh(now: date(2026, 3, 10))
        await sync.waitForWrites()

        #expect(WidgetSnapshotStore.load(from: url)?.small?.currency == "GBP")
        #expect(reloads.value == 2)
    }

    @Test func withoutAnAppGroupDoesNothing() async {
        let sync = makeSync(url: nil)
        sync.refresh()
        await sync.waitForWrites()
        #expect(reloads.value == 0)
    }

    @Test func aFailedWriteDoesNotReloadTheWidget() async throws {
        let folder = URL.temporaryDirectory.appending(path: "widget-sync-dir-\(UUID())")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let sync = makeSync(url: folder)

        sync.refresh(now: date(2026, 3, 10))
        sync.refresh(now: date(2026, 3, 10))
        await sync.waitForWrites()

        #expect(reloads.value == 0)
    }

    @Test func aNewerRefreshSupersedesAQueuedOne() async throws {
        defer { try? FileManager.default.removeItem(at: url) }
        _ = try SwiftDataBlockRepository(context: container.mainContext).create(name: "Food", currency: .pln)
        let sync = makeSync(url: url)

        sync.refresh(now: date(2026, 3, 10))
        settings.widget.currency = .gbp
        sync.refresh(now: date(2026, 3, 10))
        await sync.waitForWrites()

        #expect(WidgetSnapshotStore.load(from: url)?.small?.currency == "GBP")
        #expect(reloads.value == 1)
    }

    @Test func savingTheContextRewritesTheSnapshot() async throws {
        defer { try? FileManager.default.removeItem(at: url) }
        let sync = makeSync(url: url)
        sync.start()
        await sync.waitForWrites()
        #expect(WidgetSnapshotStore.load(from: url)?.blockCount == 0)

        _ = try SwiftDataBlockRepository(context: container.mainContext).create(name: "Food", currency: .pln)
        // The save notification arrives on the main queue at some later turn; poll (bounded) until its
        // debounced refresh has been written.
        for _ in 0..<100 where WidgetSnapshotStore.load(from: url)?.blockCount != 1 {
            await Task.yield()
            await sync.waitForWrites()
        }

        #expect(WidgetSnapshotStore.load(from: url)?.blockCount == 1)
    }

    @Test func aBurstOfScheduledRefreshesWritesOnce() async throws {
        defer { try? FileManager.default.removeItem(at: url) }
        let sync = makeSync(url: url)

        for _ in 0..<5 { sync.scheduleRefresh() }
        await sync.waitForWrites()

        #expect(reloads.value == 1)
    }

    @Test func activationRebuildsOnlyOnANewDay() async throws {
        defer { try? FileManager.default.removeItem(at: url) }
        _ = try SwiftDataBlockRepository(context: container.mainContext).create(name: "Food", currency: .pln)
        let sync = makeSync(url: url)

        sync.refresh(now: date(2026, 3, 10, hour: 9))
        await sync.waitForWrites()
        settings.widget.currency = .gbp
        sync.refreshIfNewDay(now: date(2026, 3, 10, hour: 18))
        await sync.waitForWrites()
        #expect(WidgetSnapshotStore.load(from: url)?.small?.currency == "PLN")

        sync.refreshIfNewDay(now: date(2026, 3, 11, hour: 8))
        await sync.waitForWrites()
        #expect(WidgetSnapshotStore.load(from: url)?.small?.currency == "GBP")
    }
}
