import SwiftUI
import SwiftData

struct TrendsView: View {
    @Query(sort: SpendingBlock.displayOrder) private var blocks: [SpendingBlock]

    @State private var viewModel: TrendsViewModel
    /// The month sheet's fixed detent grows with Dynamic Type so the wheels aren't clipped.
    @ScaledMetric private var monthSheetHeight: CGFloat = 340
    
    /// The top bar belongs to `MonoMainView`, so closing goes through the parent.
    var onClose: () -> Void

    init(viewModel: TrendsViewModel, onClose: @escaping () -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.onClose = onClose
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.monoBackground
                .ignoresSafeArea(.all)

            if blocks.isEmpty {
                emptyState
            } else {
                cards
                monthButton
            }
        }
        .onHorizontalSwipe(isEnabled: viewModel.expandedBlocks.isEmpty, left: onClose)
        .onDayChange { viewModel.refreshToday() }
        .sheet(isPresented: $viewModel.showMonthPicker) {
            MonthYearPickerSheet(viewModel: viewModel)
                .presentationDetents([.height(monthSheetHeight)])
                .presentationDragIndicator(.visible)
        }
    }
}

extension TrendsView {

    private var cards: some View {
        ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 16) {
                ForEach(blocks) { block in
                    let summary = viewModel.summary(for: block)
                    let isExpanded = viewModel.isExpanded(block.id)
                    
                    TrendBlockCard(
                        block: block,
                        month: viewModel.currentMonth,
                        isExpanded: isExpanded,
                        summary: summary,
                        days: isExpanded ? viewModel.days(for: block) : []
                    ) {
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
                            viewModel.toggleBlock(block.id)
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 15)
            .padding(.bottom, 110)
        }
    }

    private var monthButton: some View {
        CapsuleButton(verbatim: viewModel.currentMonth.monthYearString().uppercased()) {
            viewModel.openMonthPicker()
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 10)
    }

    private var emptyState: some View {
        EmptyStateLabel(subtitle: "Create a block on the main screen to see your trends here.")
    }
}
