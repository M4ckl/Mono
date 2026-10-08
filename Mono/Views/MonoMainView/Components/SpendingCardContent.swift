import SwiftUI

/// Today's total, the comparison with yesterday and the block name. Split from `SpendingCard`
/// so jiggle / press state changes there don't re-filter the transactions.
struct SpendingCardContent: View, Equatable {
    let block: SpendingBlock

    @Environment(\.colorScheme) private var colorScheme

    private var dividerColor: Color {
        colorScheme == .dark ? Color.white.opacity(0.2) : Color.black.opacity(0.1)
    }

    private var subtitleColor: Color {
        colorScheme == .dark ? .white.opacity(0.7) : .black.opacity(0.6)
    }

    var body: some View {
        let today = block.todayAmount

        VStack(alignment: .leading, spacing: 0) {
            AmountLabel(amount: today, currency: block.currency)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 16)
                .padding(.horizontal, 30)

            comparisonLabel(today: today)
                .padding(.horizontal, 30)
                .padding(.top, 2)

            Divider()
                .background(dividerColor)
                .padding(.horizontal, 16)
                .padding(.vertical, 16)
            
            Text(block.name.uppercased())
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(subtitleColor)
                .tracking(2)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
        }
    }

    private func comparisonLabel(today: Double) -> some View {
        let yesterday = block.yesterdayAmount
        let (icon, text, color): (String, String, Color) =
            today < yesterday ? ("arrow.down", "less than yesterday", .green) :
            today > yesterday ? ("arrow.up", "more than yesterday", .red) :
            ("equal", "same as yesterday", .gray)

        return HStack(spacing: 4) {
            Image(systemName: icon)
            Text(text)
            Spacer()
        }
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(color)
    }

    /// Model changes (new transactions, rename) still refresh it through SwiftData observation.
    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        MainActor.assumeIsolated { lhs.block.id == rhs.block.id }
    }
}
