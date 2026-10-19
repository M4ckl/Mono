import SwiftUI

/// Name, date, time and amount of one transaction. Has no background: `SwipeToDeleteRow` draws it.
struct TransactionRow: View {
    let transaction: ExpenseTransaction
    /// `nil` for a block whose stored currency isn't known.
    let currency: Currency?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if transaction.isAlive {
            content
        } else {
            Color.clear.frame(minHeight: 58)
        }
    }

    private var content: some View {
        let isLargeText = dynamicTypeSize.isAccessibilitySize
        let layout = isLargeText
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 12))

        return layout {
            VStack(alignment: .leading, spacing: 2) {
                name
                    .scaledFont(size: 17, weight: .semibold)
                    .lineLimit(isLargeText ? 3 : 1)
                    .truncationMode(.tail)
                HStack(spacing: 6) {
                    Text(transaction.date, format: .dateTime.day().month(.abbreviated).year())
                    Text(transaction.date, format: .dateTime.hour().minute())
                }
                .scaledFont(size: 13)
                .foregroundStyle(.secondary)
            }
            if !isLargeText { Spacer(minLength: 8) }
            Text(verbatim: "\(transaction.amount.centsText) \(currency?.rawValue ?? "—")")
                .scaledFont(size: 17, weight: .semibold)
                .layoutPriority(1)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(minHeight: 58)
    }

    private var name: Text {
        if let name = transaction.name {
            Text(verbatim: name)
        } else {
            Text("Expense")
        }
    }
}
