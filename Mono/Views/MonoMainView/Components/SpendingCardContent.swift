import SwiftUI

/// Today's total, the comparison with yesterday and the block name. Split from `SpendingCard` (with `.equatable()`)
/// so jiggle / press state changes there don't re-filter the transactions.
struct SpendingCardContent: View, Equatable {
    let block: SpendingBlock
    let today: Date
    /// Copied out of the model so `==` can run off the main actor without touching it.
    private let blockID: UUID

    init(block: SpendingBlock, today: Date) {
        self.block = block
        self.today = today
        self.blockID = block.id
    }

    @Environment(\.colorScheme) private var colorScheme

    private var dividerColor: Color {
        colorScheme == .dark ? Color.white.opacity(0.2) : Color.black.opacity(0.1)
    }

    private var subtitleColor: Color {
        colorScheme == .dark ? .white.opacity(0.7) : .black.opacity(0.6)
    }

    var body: some View {
        if block.isAlive {
            content
        } else {
            Color.clear
        }
    }

    private var content: some View {
        let totals = block.totals(on: today)

        return VStack(alignment: .leading, spacing: 0) {
            AmountLabel(amount: totals.day, currency: block.currencyCode)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 16)
                .padding(.horizontal, 30)

            comparisonLabel(DayComparison(today: totals.day, yesterday: totals.previousDay))
                .padding(.horizontal, 30)
                .padding(.top, 2)

            Divider()
                .background(dividerColor)
                .padding(.horizontal, 16)
                .padding(.vertical, 16)
            
            Text(verbatim: block.name.uppercased())
                .scaledFont(size: 11, weight: .medium)
                .foregroundStyle(subtitleColor)
                .tracking(2)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
        }
    }

    private func comparisonLabel(_ comparison: DayComparison) -> some View {
        let (icon, text, color): (String, LocalizedStringKey, Color) =
            switch comparison {
            case .less: ("arrow.down", "less than yesterday", Color.statusGreen(for: colorScheme))
            case .more: ("arrow.up", "more than yesterday", Color.statusRed(for: colorScheme))
            case .same: ("equal", "same as yesterday", colorScheme == .dark ? .secondary : Color.mutedText(for: colorScheme))
            }

        return HStack(spacing: 4) {
            Image(systemName: icon)
                .accessibilityHidden(true)
            Text(text)
            Spacer()
        }
        .scaledFont(size: 12, weight: .medium)
        .foregroundStyle(color)
    }

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.blockID == rhs.blockID && lhs.today == rhs.today
    }
}
