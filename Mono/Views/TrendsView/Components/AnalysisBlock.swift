import SwiftUI

struct AnalysisBlock: View {
    let label: LocalizedStringKey
    let amount: Decimal
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 6) {
            Text(label)
                .scaledFont(size: 11, weight: .bold)
                .tracking(1)
                .foregroundStyle(Color.mutedText(for: colorScheme))

            Text(verbatim: amount.amountText)
                .scaledFont(size: 17, weight: .semibold)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .secondaryBlock()
        .accessibilityElement(children: .combine)
    }
}
