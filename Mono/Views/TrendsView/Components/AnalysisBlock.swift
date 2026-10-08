import SwiftUI

struct AnalysisBlock: View {
    let label: String
    let amount: Double
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 6) {
            Text(label)
                .font(.system(size: 10, weight: .bold))
                .tracking(1)
                .foregroundStyle(Color.mutedText(for: colorScheme))

            Text(Self.formatted(amount))
                .font(.system(size: 17, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .secondaryBlock()
    }

    static func formatted(_ amount: Double) -> String {
        amount.formatted(.number.precision(.fractionLength(0...2)))
    }
}
