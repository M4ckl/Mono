import SwiftUI

/// Amount + currency on one baseline. Steps the font down 3pt (up to 4 sizes) before wrapping the currency to a second line.
/// One `Text` keeps its identity across every size (a `ViewThatFits` swapped views, so a big amount changed without
/// the numeric animation); the size is picked from the measured natural width, which scales with the font size.
struct AmountLabel: View {
    let amount: Decimal
    /// `nil` for a block whose stored currency isn't known.
    let currency: Currency?
    var size: CGFloat = 60
    var weight: Font.Weight = .semibold
    var alignment: HorizontalAlignment = .leading

    private let currencySize: CGFloat = 20
    private let step: CGFloat = 3
    private let steps = 4
    private let spacing: CGFloat = 6

    @State private var availableWidth: CGFloat = 0
    @State private var amountWidth: CGFloat = 0
    @State private var currencyWidth: CGFloat = 0

    var body: some View {
        let index = fittingStep
        let wraps = index == nil
        let fontSize = size - CGFloat(index ?? steps - 1) * step
        let layout = wraps
            ? AnyLayout(VStackLayout(alignment: alignment, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: spacing))

        layout {
            amountText(size: fontSize)
                // A safety net only: the size is already picked to fit, so this never shrinks a measured line.
                .minimumScaleFactor(wraps ? 0.6 : 0.8)
                .layoutPriority(1)
            currencyText
                .fixedSize()
        }
        // `minWidth: 0`: without it the frame grows to a too-wide child, so the measured width always "fit"
        // and a big amount pushed the card past the screen edges.
        .frame(minWidth: 0, maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center))
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { availableWidth = $0 }
        .background { measurements }
        .animation(.smooth(duration: 0.35), value: amount)
        .animation(.smooth(duration: 0.3), value: wraps)
        .accessibilityElement(children: .combine)
    }

    /// The first step whose line fits, `nil` to wrap. Before the first measurement: the full size.
    private var fittingStep: Int? {
        guard availableWidth > 0, amountWidth > 0 else { return 0 }
        for index in 0..<steps {
            let scale = (size - CGFloat(index) * step) / size
            // 1pt of slack for rounding in the measured widths.
            if amountWidth * scale + spacing + currencyWidth <= availableWidth + 1 { return index }
        }
        return nil
    }

    /// Hidden, unconstrained copies at the full size.
    private var measurements: some View {
        ZStack {
            Text(verbatim: amount.amountText)
                .scaledFont(size: size, weight: weight, relativeTo: .largeTitle)
                .fixedSize()
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { amountWidth = $0 }
            currencyText
                .fixedSize()
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { currencyWidth = $0 }
        }
        .hidden()
        .accessibilityHidden(true)
    }

    private func amountText(size: CGFloat) -> some View {
        Text(verbatim: amount.amountText)
            .scaledFont(size: size, weight: weight, relativeTo: .largeTitle)
            .lineLimit(1)
            .contentTransition(.numericText(value: amount.doubleValue))
    }

    private var currencyText: some View {
        Text(verbatim: currency?.rawValue ?? "—")
            .scaledFont(size: currencySize, weight: .medium)
            .foregroundStyle(.secondary)
    }
}
