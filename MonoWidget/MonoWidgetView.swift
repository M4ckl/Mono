import SwiftUI
import WidgetKit

struct MonoWidgetView: View {
    let entry: MonoEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.widgetRenderingMode) private var renderingMode
    @ScaledMetric(relativeTo: .caption2) private var labelSize: CGFloat = 11

    private var snapshot: WidgetSnapshot { entry.snapshot }

    var body: some View {
        content
            // The app's own language, which can differ from the device's.
            .environment(\.locale, snapshot.languageCode.map(Locale.init(identifier:)) ?? .autoupdatingCurrent)
            .widgetURL(WidgetSnapshot.addExpenseURL)
            .containerBackground(for: .widget) {
                colorScheme == .dark ? Color.black : Color(white: 0.945)
            }
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .systemMedium:
            if let panel = snapshot.medium {
                WidgetPanelView(panel: panel, today: todayIndex, style: .medium, fill: pillFill) { header }
            } else {
                noBlocks
            }
        case .systemLarge:
            if snapshot.large.isEmpty {
                noBlocks
            } else {
                large
            }
        default:
            if let panel = snapshot.small {
                small(panel)
            } else {
                noBlocks
            }
        }
    }

    private func small(_ panel: WidgetSnapshot.Panel) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Spacer(minLength: 8)
            WidgetAmountView(panel: panel, amountSize: 30)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var large: some View {
        let isCompact = snapshot.large.count > 2
        return VStack(alignment: .leading, spacing: isCompact ? 8 : 12) {
            header
            ForEach(Array(snapshot.large.enumerated()), id: \.offset) { index, panel in
                if index > 0 { Divider() }
                WidgetPanelView(panel: panel, today: todayIndex, style: isCompact ? .compact : .large, fill: pillFill) {
                    EmptyView()
                }
            }
        }
    }

    private var header: some View {
        Text("THIS MONTH")
            .font(.system(size: labelSize, weight: .bold))
            .tracking(1)
            .foregroundStyle(.secondary)
    }

    private var noBlocks: some View {
        VStack(alignment: .leading) {
            header
            Spacer()
            Text("NO BLOCKS YET")
                .font(.system(size: labelSize + 2, weight: .bold))
                .tracking(1)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    /// Clear and tinted home screens paint every color in one tint and keep only its opacity, so a solid
    /// fill would match the text; there the pills are a faint wash instead.
    private var pillFill: Color {
        guard renderingMode == .fullColor else { return Color.primary.opacity(0.14) }
        return colorScheme == .dark ? Color(white: 0.12) : Color.white
    }

    /// The last day the charts draw; `nil` draws the whole month.
    private var todayIndex: Int? {
        let components = Calendar.current.dateComponents([.year, .month, .day], from: entry.date)
        guard components.year == snapshot.year, components.month == snapshot.month, let day = components.day else { return nil }
        return day - 1
    }
}

/// "TOTAL SPENT" or "SPENT <BLOCK>" over the amount and its currency.
private struct WidgetAmountView: View {
    let panel: WidgetSnapshot.Panel
    /// Display-sized and fixed; it shrinks to fit instead of following Dynamic Type.
    let amountSize: CGFloat
    @ScaledMetric(relativeTo: .caption2) private var titleSize: CGFloat = 11

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            title
                .font(.system(size: titleSize, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .privacySensitive(panel.blockName != nil)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(verbatim: panel.total.amountText)
                    .widgetAccentable()
                    .font(.system(size: amountSize, weight: .bold))
                    .contentTransition(.numericText())
                Text(verbatim: panel.currency)
                    .font(.system(size: amountSize * 0.45, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .privacySensitive()
        }
    }

    private var title: Text {
        if let name = panel.blockName {
            Text("SPENT \(name.uppercased())")
        } else {
            Text("TOTAL SPENT")
        }
    }
}

/// The medium widget's layout, also one block of the large widget: amount on the left, a small chart on the
/// right, needs / extra / wants below.
private struct WidgetPanelView<Header: View>: View {
    enum Style {
        case medium, large, compact
    }

    let panel: WidgetSnapshot.Panel
    let today: Int?
    let style: Style
    let fill: Color
    @ViewBuilder let header: () -> Header

    var body: some View {
        VStack(spacing: style == .compact ? 6 : 10) {
            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    header()
                    Spacer(minLength: 0)
                    WidgetAmountView(panel: panel, amountSize: amountSize)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                WidgetLineChart(values: panel.dailyTotals.map(\.doubleValue), today: today)
                    .frame(width: 120)
                    .frame(maxHeight: .infinity)
                    .widgetAccentable()
                    .accessibilityHidden(true)
                    .privacySensitive()
            }
            HStack(spacing: 6) {
                AnalysisPill(label: "NEEDS", amount: panel.needs, fill: fill, isCompact: style == .compact)
                AnalysisPill(label: "EXTRA", amount: panel.extra, fill: fill, isCompact: style == .compact)
                AnalysisPill(label: "WANTS", amount: panel.wants, fill: fill, isCompact: style == .compact)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private var amountSize: CGFloat {
        switch style {
        case .medium, .large: 26
        case .compact: 20
        }
    }
}

private struct AnalysisPill: View {
    let label: LocalizedStringKey
    let amount: Decimal
    let fill: Color
    let isCompact: Bool
    @ScaledMetric(relativeTo: .caption2) private var labelSize: CGFloat = 11
    @ScaledMetric(relativeTo: .footnote) private var amountSize: CGFloat = 13

    var body: some View {
        VStack(spacing: 1) {
            Text(label)
                .font(.system(size: labelSize, weight: .bold))
                .tracking(0.8)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(.secondary)
            Text(verbatim: amount.amountText)
                .font(.system(size: isCompact ? amountSize - 1 : amountSize, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .privacySensitive()
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 4)
        .padding(.vertical, isCompact ? 4 : 6)
        .background(fill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
