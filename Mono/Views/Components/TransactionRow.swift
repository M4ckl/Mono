import SwiftUI

/// Date, time and amount of one transaction. Has no background: `SwipeToDeleteRow` draws it.
struct TransactionRow: View {
    let transaction: ExpenseTransaction
    let currency: String

    var body: some View {
        HStack(spacing: 12) {
            Text(transaction.date.formatted(.dateTime.day().month(.abbreviated).year()))
                .font(.system(size: 17, weight: .semibold))
            Text(transaction.date.formatted(.dateTime.hour().minute()))
                .font(.system(size: 15))
                .foregroundStyle(.secondary)
            Spacer()
            Text("\(transaction.amount.formatted(.number.precision(.fractionLength(2)))) \(currency)")
                .font(.system(size: 17, weight: .semibold))
        }
        .padding(.horizontal, 16)
        .frame(height: 58)
    }
}
