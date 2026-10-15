import SwiftUI

struct TransactionHistoryView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var viewModel: TransactionHistoryViewModel

    init(viewModel: TransactionHistoryViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                Picker("Sort by", selection: $viewModel.sortOrder) {
                    ForEach(TransactionSortOrder.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.vertical, 10)

                ForEach(viewModel.transactions) { transaction in
                    SwipeToDeleteRow {
                        viewModel.delete(transaction)
                    } content: {
                        TransactionRow(transaction: transaction, currency: viewModel.block.currencyCode)
                    }
                    .transition(.swipeDeleteRow)
                }

                if viewModel.transactions.isEmpty {
                    NoTransactionsLabel()
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
        .background(Color.monoBackground.ignoresSafeArea())
        .animation(.snappy, value: viewModel.sortOrder)
        .errorAlert($viewModel.errorMessage)
        .navigationBarBackButtonHidden(true)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                GlassCircleButton(systemName: "chevron.left", label: "Back") { dismiss() }
            }
            .sharedBackgroundVisibility(.hidden)

            ToolbarItem(placement: .principal) {
                Text("HISTORY")
                    .scaledFont(size: 16, weight: .bold)
                    .tracking(1)
            }
        }
    }
}
