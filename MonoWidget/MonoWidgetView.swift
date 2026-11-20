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
            .environment(\.locale, locale)
            .environment(\.colorScheme, scheme)
            .widgetURL(WidgetSnapshot.addExpenseURL)
            .containerBackground(for: .widget) {
                scheme == .dark ? Color.black : Color.white
            }
    }

    /// Settings → Widget → Theme. Clear and tinted home screens draw their own look, so only full color is forced.
    private var scheme: ColorScheme {
        guard renderingMode == .fullColor else { return colorScheme }
        switch snapshot.appearance {
        case "light": return .light
        case "dark": return .dark
        default: return colorScheme
        }
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .systemMedium:
            if let panel = snapshot.medium {
                WidgetPanelView(panel: panel, month: monthName, today: todayIndex, style: .medium, fill: pillFill)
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
            WidgetAmountView(panel: panel, month: monthName, amountSize: 30)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var large: some View {
        let isCompact = snapshot.large.count > 2
        return VStack(alignment: .leading, spacing: isCompact ? 8 : 12) {
            ForEach(Array(snapshot.large.enumerated()), id: \.offset) { index, panel in
                if index > 0 { Divider() }
                WidgetPanelView(panel: panel, month: monthName, today: todayIndex, style: isCompact ? .compact : .large, fill: pillFill)
            }
        }
    }

    private var locale: Locale {
        snapshot.languageCode.map(Locale.init(identifier:)) ?? .autoupdatingCurrent
    }

    /// The snapshot's month as a standalone name ("NOVEMBER"), in the app's language.
    private var monthName: String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateFormat = "LLLL"
        let date = Calendar.autoupdatingCurrent.gregorianMatching.date(from: DateComponents(year: snapshot.year, month: snapshot.month, day: 1)) ?? entry.date
        return formatter.string(from: date).uppercased(with: locale)
    }

    private var noBlocks: some View {
        VStack(alignment: .leading) {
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
        return scheme == .dark ? Color(white: 0.12) : Color(white: 0.945)
    }

    /// The last day the charts draw; `nil` draws the whole month.
    private var todayIndex: Int? {
        let components = Calendar.autoupdatingCurrent.gregorianMatching.dateComponents([.year, .month, .day], from: entry.date)
        guard components.year == snapshot.year, components.month == snapshot.month, let day = components.day else { return nil }
        return day - 1
    }
}

/// "TOTAL SPENT" or "SPENT <BLOCK>", "IN <MONTH>" below, over the amount and its currency.
private struct WidgetAmountView: View {
    let panel: WidgetSnapshot.Panel
    let month: String
    /// Display-sized and fixed; it shrinks to fit instead of following Dynamic Type.
    let amountSize: CGFloat
    @ScaledMetric(relativeTo: .caption2) private var titleSize: CGFloat = 11
    /// The app's language (set by `MonoWidgetView`), so the block name is uppercased by its rules.
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            title
                .font(.system(size: titleSize, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .privacySensitive(panel.blockName != nil)
            Text("IN \(month)")
                .font(.system(size: titleSize, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .padding(.bottom, 2)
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
            Text("SPENT \(name.uppercased(with: locale))")
        } else {
            Text("TOTAL SPENT")
        }
    }
}

/// The medium widget's layout, also one block of the large widget: amount on the left, a small chart on the
/// right, needs / extra / wants below.
private struct WidgetPanelView: View {
    enum Style {
        case medium, large, compact
    }

    let panel: WidgetSnapshot.Panel
    let month: String
    let today: Int?
    let style: Style
    let fill: Color

    var body: some View {
        VStack(spacing: style == .compact ? 6 : 10) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    WidgetAmountView(panel: panel, month: month, amountSize: amountSize)
                    Spacer(minLength: 0)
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
