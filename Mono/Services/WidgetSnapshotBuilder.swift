import Foundation

/// Builds the widgets' `WidgetSnapshot` for the current month from `WidgetSettings`. Every panel is converted to
/// the widget currency. Pure: `now` and `calendar` are injected.
nonisolated enum WidgetSnapshotBuilder {

    struct Block: Sendable {
        let id: UUID
        let name: String
        let currencyCode: String
        /// `nil` for an unknown code: never converted with a guessed rate; left out of the total, shown unconverted alone.
        let currency: Currency?
        let entries: [SpendingEntry]
    }

    /// `blocks` in display order; `language` is an `AppLanguage` code, `nil` for the device language.
    static func build(blocks: [Block], settings: WidgetSettings, currency target: Currency, language: String? = nil,
                      now: Date, calendar: Calendar, converter: any CurrencyConverter) -> WidgetSnapshot {
        let calendar = calendar.gregorianMatching
        let components = calendar.dateComponents([.year, .month], from: now)
        let ids = blocks.map(\.id)

        func panel(name: String?, currency: String, parts: [(Block, Decimal)]) -> WidgetSnapshot.Panel {
            makePanel(name: name, currency: currency, parts: parts, now: now, calendar: calendar, converter: converter)
        }

        func panel(_ source: WidgetSettings.Source) -> WidgetSnapshot.Panel {
            switch source {
            case .total:
                let parts = blocks.compactMap { block in
                    block.currency.map { (block, converter.rate(from: $0, to: target)) }
                }
                return panel(name: nil, currency: target.rawValue, parts: parts)
            case let .block(id):
                guard let block = blocks.first(where: { $0.id == id }) else { return panel(.total) }
                guard let currency = block.currency else {
                    return panel(name: block.name, currency: block.currencyCode, parts: [(block, 1)])
                }
                return panel(name: block.name, currency: target.rawValue,
                             parts: [(block, converter.rate(from: currency, to: target))])
            }
        }

        let isEmpty = blocks.isEmpty
        return WidgetSnapshot(
            year: components.year ?? 0,
            month: components.month ?? 0,
            blockCount: blocks.count,
            languageCode: language,
            appearance: settings.theme == .system ? nil : settings.theme.rawValue,
            small: isEmpty ? nil : panel(settings.resolvedSource(for: .small, among: ids)),
            medium: isEmpty ? nil : panel(settings.resolvedSource(for: .medium, among: ids)),
            large: settings.largeBlocks(among: ids).map { panel(.block($0)) }
        )
    }

    /// Sums `parts`, each block's amounts multiplied by its rate; the analysis floors follow each block's currency.
    private static func makePanel(name: String?, currency: String, parts: [(Block, Decimal)],
                                  now: Date, calendar: Calendar, converter: any CurrencyConverter) -> WidgetSnapshot.Panel {
        let calendar = calendar.gregorianMatching
        let dayCount = calendar.range(of: .day, in: .month, for: now)?.count ?? 0
        var total: Decimal = 0
        var needs: Decimal = 0
        var extra: Decimal = 0
        var wants: Decimal = 0
        var daily = [Decimal](repeating: 0, count: dayCount)

        for (block, rate) in parts {
            let summary = SpendingAggregator.monthSummary(
                entries: block.entries, month: now, calendar: calendar,
                floors: .for(block.currency, converter: converter)
            )
            total += summary.total * rate
            needs += summary.analysis.needs * rate
            extra += summary.analysis.extra * rate
            wants += summary.analysis.wants * rate
            let days = SpendingAggregator.daysOfMonth(entries: summary.entries, month: now, now: now, calendar: calendar)
            for point in days where daily.indices.contains(point.day - 1) {
                daily[point.day - 1] += point.amount * rate
            }
        }

        // Rounded on their own, the parts can miss the rounded total by a cent; the largest part takes the gap.
        let roundedTotal = total.roundedToCents()
        var split = [needs, extra, wants].map { $0.roundedToCents() }
        if let largest = split.indices.max(by: { split[$0] < split[$1] }) {
            split[largest] += roundedTotal - split.reduce(0, +)
        }

        return WidgetSnapshot.Panel(
            blockName: name,
            currency: currency,
            total: roundedTotal,
            needs: split[0],
            extra: split[1],
            wants: split[2],
            dailyTotals: daily.map { $0.roundedToCents() }
        )
    }
}
