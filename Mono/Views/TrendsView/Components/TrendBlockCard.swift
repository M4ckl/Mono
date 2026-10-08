import SwiftUI

/// Computes the month data once per input change and hands it to `TrendBlockCardContent`, which owns
/// the tapped-day state, so chart taps don't re-run the aggregation.
struct TrendBlockCard: View, Equatable {
    let block: SpendingBlock
    let month: Date
    let isExpanded: Bool
    let onToggle: () -> Void

    var body: some View {
        let summary = SpendingAggregator.monthSummary(
            entries: block.transactions.map(\.entry),
            month: month,
            calendar: .current
        )
        let days = isExpanded
            ? SpendingAggregator.daysOfMonth(entries: summary.entries, month: month, now: .now, calendar: .current)
            : []

        TrendBlockCardContent(
            block: block,
            month: month,
            isExpanded: isExpanded,
            summary: summary,
            days: days,
            onToggle: onToggle
        )
    }

    /// Skips re-rendering untouched cards when a sibling expands (the closure isn't comparable).
    /// Transaction changes still refresh it: SwiftData models are observed independently.
    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        MainActor.assumeIsolated {
            lhs.block.id == rhs.block.id && lhs.month == rhs.month && lhs.isExpanded == rhs.isExpanded
        }
    }
}
