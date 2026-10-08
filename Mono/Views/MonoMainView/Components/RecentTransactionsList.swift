import SwiftUI

struct RecentTransactionsList: View {
    let viewModel: EditBlockViewModel

    var body: some View {
        let recent = viewModel.recentTransactions

        ForEach(recent) { transaction in
            SwipeToDeleteRow {
                withAnimation(.smooth(duration: 0.5)) { viewModel.deleteTransaction(transaction) }
            } content: {
                TransactionRow(transaction: transaction, currency: viewModel.block.currency)
            }
            .transition(.swipeDeleteRow)
        }

        if recent.isEmpty {
            Text("No transactions yet")
                .font(.system(size: 15))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.top, 16)
        }
    }
}
