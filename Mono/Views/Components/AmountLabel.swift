import SwiftUI

/// Amount + currency on one baseline. Steps the font down 3pt (up to 4 sizes) before wrapping the currency to a second line.
struct AmountLabel: View {
    let amount: Decimal
    /// `nil` for a block whose stored currency isn't known.
    let currency: Currency?
    var size: CGFloat = 60
    var weight: Font.Weight = .semibold
    var alignment: HorizontalAlignment = .leading

    private let currencySize: CGFloat = 20
    private let step: CGFloat = 3

    var body: some View {
        ViewThatFits(in: .horizontal) {
            ForEach(0..<4) { index in
                line(size: size - CGFloat(index) * step)
            }

            VStack(alignment: alignment, spacing: 0) {
                amountText(size: size - 3 * step)
                    .minimumScaleFactor(0.6)
                currencyText
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func line(size: CGFloat) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            amountText(size: size).fixedSize()
            currencyText.fixedSize()
        }
    }

    private func amountText(size: CGFloat) -> some View {
        Text(verbatim: amount.amountText)
            .scaledFont(size: size, weight: weight, relativeTo: .largeTitle)
            .lineLimit(1)
            .contentTransition(.numericText())
    }

    private var currencyText: some View {
        Text(verbatim: currency?.rawValue ?? "—")
            .scaledFont(size: currencySize, weight: .medium)
            .foregroundStyle(.secondary)
    }
}
