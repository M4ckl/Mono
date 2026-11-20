import Foundation
import SwiftData
import WidgetKit
import os

/// Keeps the widget's snapshot in step with the store and reloads the widget. Models are read on the main actor;
/// the snapshot is built and written in the background, one write at a time, skipping superseded rebuilds.
final class WidgetSync {
    private let context: ModelContext
    private let settings: any SettingsStore
    private let converter: any CurrencyConverter
    private let snapshotURL: URL?
    private let calendar: Calendar
    private let reload: () -> Void
    private let debounce: Duration
    private var observer: (any NSObjectProtocol)?
    private var pendingRefresh: Task<Void, Never>?
    /// The latest build-and-write; the next one waits for it, so files are written in order.
    private var write: Task<Void, Never>?
    /// Bumped by every `refresh()`; a queued rebuild whose number is no longer current is skipped.
    private var generation = 0
    private var lastSnapshot: WidgetSnapshot?
    private var lastRefreshDay: Date?

    init(context: ModelContext, settings: any SettingsStore, converter: any CurrencyConverter,
         snapshotURL: URL? = WidgetSnapshotStore.defaultURL, calendar: Calendar = .autoupdatingCurrent,
         debounce: Duration = .milliseconds(300),
         reload: @escaping () -> Void = { WidgetCenter.shared.reloadTimelines(ofKind: WidgetSnapshot.kind) }) {
        self.context = context
        self.settings = settings
        self.converter = converter
        self.snapshotURL = snapshotURL
        self.calendar = calendar.gregorianMatching
        self.debounce = debounce
        self.reload = reload
    }

    isolated deinit {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        pendingRefresh?.cancel()
        write?.cancel()
    }

    func start() {
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(
            forName: ModelContext.didSave, object: context, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.scheduleRefresh() }
        }
        refresh()
    }

    /// Coalesces a burst of saves or setting changes into one rebuild.
    func scheduleRefresh() {
        pendingRefresh?.cancel()
        let debounce = debounce
        pendingRefresh = Task { [weak self] in
            do { try await Task.sleep(for: debounce) } catch { return }
            self?.refresh()
        }
    }

    /// For app activation: saves already keep the snapshot current, so only a new day (chart's "today",
    /// a new month) needs the full rebuild.
    func refreshIfNewDay(now: Date = .now) {
        if let lastRefreshDay, calendar.isDate(lastRefreshDay, inSameDayAs: now) { return }
        refresh(now: now)
    }

    func refresh(now: Date = .now) {
        guard let snapshotURL else { return }
        let blocks: [WidgetSnapshotBuilder.Block]
        do {
            blocks = try context.fetch(FetchDescriptor<SpendingBlock>(sortBy: SpendingBlock.displayOrder)).map {
                .init(id: $0.id, name: $0.name, currencyCode: $0.currency, currency: $0.currencyCode, entries: $0.transactions.map(\.entry))
            }
        } catch {
            Logger.persistence.error("Widget snapshot fetch failed: \(error)")
            return
        }
        // Only after a successful fetch: a failed one must not cancel the queued writes.
        generation += 1
        let generation = generation
        let widgetSettings = settings.widget
        let input = Input(
            blocks: blocks,
            settings: widgetSettings,
            currency: widgetSettings.currency ?? settings.defaultCurrency,
            language: settings.language.locale?.identifier,
            now: now,
            calendar: calendar,
            // Frozen for this build: a rate change during it must not mix old and new rates across blocks.
            converter: (converter as? UserRatesConverter)?.frozen ?? converter
        )

        let previous = write
        write = Task { [weak self] in
            await previous?.value
            guard let self, generation == self.generation, !Task.isCancelled else { return }
            let snapshot = await Self.build(input)
            guard snapshot != self.lastSnapshot else {
                self.lastRefreshDay = now
                return
            }
            do {
                try await Self.save(snapshot, to: snapshotURL)
                self.lastSnapshot = snapshot
                self.lastRefreshDay = now
                self.reload()
            } catch {
                Logger.persistence.error("Widget snapshot write failed: \(error)")
            }
        }
    }

    /// Waits for a debounced refresh and the queued writes; for tests.
    func waitForWrites() async {
        await pendingRefresh?.value
        await write?.value
    }

    private struct Input: Sendable {
        let blocks: [WidgetSnapshotBuilder.Block]
        let settings: WidgetSettings
        let currency: Currency
        let language: String?
        let now: Date
        let calendar: Calendar
        let converter: any CurrencyConverter
    }

    @concurrent
    private nonisolated static func build(_ input: Input) async -> WidgetSnapshot {
        WidgetSnapshotBuilder.build(blocks: input.blocks, settings: input.settings, currency: input.currency,
                                    language: input.language, now: input.now, calendar: input.calendar,
                                    converter: input.converter)
    }

    @concurrent
    private nonisolated static func save(_ snapshot: WidgetSnapshot, to url: URL) async throws {
        try WidgetSnapshotStore.save(snapshot, to: url)
    }
}
