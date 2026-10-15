import SwiftUI

/// The latest transactions on the Edit block screen, with swipe-to-delete.
struct RecentTransactionsList: View {
    let viewModel: TransactionHistoryViewModel

    var body: some View {
        let recent = viewModel.recent

        ForEach(recent) { transaction in
            SwipeToDeleteRow {
                viewModel.delete(transaction)
            } content: {
                TransactionRow(transaction: transaction, currency: viewModel.block.currencyCode)
            }
            .transition(.swipeDeleteRow)
        }

        if recent.isEmpty {
            NoTransactionsLabel()
        }
    }
}
