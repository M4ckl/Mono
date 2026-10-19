import SwiftUI

struct TransactionHistoryView: View {
    @State private var viewModel: TransactionHistoryViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
                    .transition(reduceMotion ? .opacity : .swipeDeleteRow)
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
        .navigationTitle("HISTORY")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                ScreenTitle("HISTORY")
            }
        }
    }
}
