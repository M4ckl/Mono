import SwiftUI

/// The visible card: header with the total (or the tapped day), the analysis pills and the chart.
/// Owns the tapped-day state so taps don't re-run the aggregation in `TrendBlockCard`.
struct TrendBlockCardContent: View {
    let block: SpendingBlock
    let month: Date
    let isExpanded: Bool
    let summary: SpendingAggregator.MonthSummary
    let days: [DayPoint]
    let onToggle: () -> Void

    @State private var selectedDay: Int?

    var body: some View {
        VStack(spacing: 20) {
            header(summary: summary, days: days)

            if isExpanded {
                expandedContent(summary: summary, days: days)
                    .transition(.opacity)
            }
        }
        .padding(.top, 22)
        .padding(.bottom, isExpanded ? 12 : 22)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .glassCard()
        .onChange(of: month) { selectedDay = nil }
        .onChange(of: isExpanded) { selectedDay = nil }
    }

    private func header(summary: SpendingAggregator.MonthSummary, days: [DayPoint]) -> some View {
        VStack(spacing: 16) {
            Text(block.name.uppercased())
                .font(.system(size: 16, weight: .semibold))
                .tracking(2)
                .frame(maxWidth: .infinity)
                .overlay(alignment: .trailing) {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }

            totalSection(summary: summary, days: days)
                .frame(maxWidth: .infinity, alignment: isExpanded ? .leading : .center)
        }
        .padding(.horizontal, 24)
        .contentShape(Rectangle())
        .onTapGesture(perform: onToggle)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
        .accessibilityHint(isExpanded ? "Collapses the details" : "Shows the details")
    }

    private func expandedContent(summary: SpendingAggregator.MonthSummary, days: [DayPoint]) -> some View {
        VStack(spacing: 20) {
            analysisBlocks(summary.analysis)
                .padding(.horizontal, 20)

            SpendingLineChart(points: days, selectedDay: $selectedDay)
                .id(month)
        }
    }

    @ViewBuilder
    private func analysisBlocks(_ analysis: TrendAnalysis) -> some View {
        let needs = AnalysisBlock(label: "NEEDS", amount: analysis.needs)
        let extra = AnalysisBlock(label: "EXTRA", amount: analysis.extra)
        let wants = AnalysisBlock(label: "WANTS", amount: analysis.wants)
        let longest = [analysis.needs, analysis.extra, analysis.wants]
            .map { AnalysisBlock.formatted($0).count }
            .max() ?? 0

        if longest > 8 {
            VStack(spacing: 10) {
                HStack(spacing: 10) { needs; extra }
                wants
            }
        } else {
            HStack(spacing: 10) { needs; extra; wants }
        }
    }

    private func totalSection(summary: SpendingAggregator.MonthSummary, days: [DayPoint]) -> some View {
        let selected = selectedDay.flatMap { day in days.first { $0.day == day } }
        let amount = selected?.amount ?? summary.total

        return VStack(alignment: isExpanded ? .leading : .center, spacing: 4) {
            Text(selected.map { dayTitle($0.day) } ?? "TOTAL SPENT")
                .font(.system(size: 12, weight: .bold))
                .tracking(1)
                .foregroundStyle(.secondary)

            AmountLabel(
                amount: amount,
                currency: block.currency,
                size: 44,
                weight: .bold,
                alignment: isExpanded ? .leading : .center,
                currencyColor: .secondary
            )
        }
    }

    private func dayTitle(_ day: Int) -> String {
        let calendar = Calendar.current
        let start = calendar.dateInterval(of: .month, for: month)?.start ?? month
        let date = calendar.date(byAdding: .day, value: day - 1, to: start) ?? start
        return date.formatted(.dateTime.day().month(.abbreviated)).uppercased()
    }
}
