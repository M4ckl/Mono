import SwiftUI

struct TransactionHistoryView: View {
    @State private var viewModel: TransactionHistoryViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @Environment(\.presentsInPane) private var presentsInPane
    /// iPhone Duo's vertical bar shows only system buttons.
    @State private var isToolbarVertical = false

    private var usesSystemBar: Bool { isToolbarVertical || presentsInPane }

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
        .scrollIndicators(.hidden)
        .background(Color.monoBackground.ignoresSafeArea())
        .animation(.snappy, value: viewModel.sortOrder)
        .errorAlert($viewModel.errorMessage)
        .navigationTitle("HISTORY")
        .navigationBarTitleDisplayMode(.inline)
        // Its own glass Back on a horizontal bar (the edge swipe goes with the system one); the system one in a
        // vertical bar or a pane.
        .navigationBarBackButtonHidden(!usesSystemBar)
        .onHorizontalSwipe(isEnabled: !usesSystemBar, right: { dismiss() })
        .readsVerticalToolbar($isToolbarVertical)
        .toolbar {
            ToolbarItem(placement: .principal) {
                ScreenTitle("HISTORY")
            }
            if !usesSystemBar {
                TopBarButton("Back", systemImage: "chevron.left", placement: .topBarLeading, usesSystemStyle: false) { dismiss() }
            }
        }
    }
}
