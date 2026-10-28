import SwiftUI

/// One block's month: header with the total (or the tapped day), the analysis pills and the chart.
/// The month data comes from `TrendsViewModel`; the card only owns the tapped-day state.
struct TrendBlockCard: View {
    let block: SpendingBlock
    let month: Date
    let isExpanded: Bool
    let summary: SpendingAggregator.MonthSummary
    let days: [DayPoint]
    let onToggle: () -> Void

    @State private var selectedDay: Int?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(spacing: 20) {
            header

            if isExpanded {
                expandedContent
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

    private var header: some View {
        VStack(spacing: 16) {
            Text(verbatim: block.name.uppercased())
                .scaledFont(size: 16, weight: .semibold)
                .tracking(2)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
                .frame(maxWidth: .infinity)
                .overlay(alignment: .trailing) {
                    Image(systemName: "chevron.down")
                        .scaledFont(size: 13, weight: .bold)
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }

            totalSection
                .frame(maxWidth: .infinity, alignment: isExpanded ? .leading : .center)
        }
        .padding(.horizontal, 24)
        .contentShape(Rectangle())
        .onTapGesture(perform: onToggle)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(isExpanded ? Text("Expanded") : Text("Collapsed"))
        .accessibilityHint(isExpanded ? Text("Collapses the details") : Text("Shows the details"))
    }

    private var expandedContent: some View {
        VStack(spacing: 20) {
            analysisBlocks(summary.analysis)
                .padding(.horizontal, 20)

            SpendingLineChart(points: days, currency: block.currencyCode, selectedDay: $selectedDay)
                .id(month)
        }
    }

    @ViewBuilder
    private func analysisBlocks(_ analysis: TrendAnalysis) -> some View {
        let needs = AnalysisBlock(label: "NEEDS", amount: analysis.needs)
        let extra = AnalysisBlock(label: "EXTRA", amount: analysis.extra)
        let wants = AnalysisBlock(label: "WANTS", amount: analysis.wants)
        let longest = [analysis.needs, analysis.extra, analysis.wants]
            .map { $0.amountText.count }
            .max() ?? 0

        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 10) { needs; extra; wants }
        } else if longest > 8 {
            VStack(spacing: 10) {
                HStack(spacing: 10) { needs; extra }
                wants
            }
        } else {
            HStack(spacing: 10) { needs; extra; wants }
        }
    }

    private var totalSection: some View {
        let selected = selectedDay.flatMap { day in days.first { $0.day == day } }
        let amount = selected?.amount ?? summary.total

        return VStack(alignment: isExpanded ? .leading : .center, spacing: 4) {
            title(for: selected)
                .scaledFont(size: 12, weight: .bold)
                .tracking(1)
                // Small text: `.secondary` is too faint on the light card.
                .foregroundStyle(Color.mutedText(for: colorScheme))

            AmountLabel(
                amount: amount,
                currency: block.currencyCode,
                size: 44,
                weight: .bold,
                alignment: isExpanded ? .leading : .center
            )
        }
    }

    private func title(for day: DayPoint?) -> Text {
        guard let day else { return Text("TOTAL SPENT") }
        return Text(verbatim: day.date.formatted(.dateTime.day().month(.abbreviated).locale(locale)).uppercased(with: locale))
    }
}
