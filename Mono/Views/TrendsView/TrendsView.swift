import SwiftUI
import SwiftData

struct TrendsView: View {
    @Query(sort: SpendingBlock.displayOrder) private var blocks: [SpendingBlock]

    @State private var viewModel: TrendsViewModel
    /// The month sheet's fixed detent grows with Dynamic Type so the wheels aren't clipped.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @ScaledMetric private var monthSheetHeight: CGFloat = 340
    
    /// The top bar belongs to `MonoMainView`, so closing goes through the parent.
    /// `nil` when shown as the two-pane secondary pane, which is never closed.
    private let onClose: (() -> Void)?

    init(viewModel: TrendsViewModel, onClose: (() -> Void)? = nil) {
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
            }
        }
        .onHorizontalSwipe(isEnabled: onClose != nil && viewModel.expandedBlocks.isEmpty, left: onClose)
        .onDayChange { viewModel.refreshToday() }
        .paneSheet(isPresented: $viewModel.showMonthPicker, detents: [.height(monthSheetHeight), .large]) {
            MonthYearPickerSheet(viewModel: viewModel)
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
                        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.45, dampingFraction: 0.85)) {
                            viewModel.toggleBlock(block.id)
                        }
                    }
                    .readableColumn(maxWidth: 640)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 15)
            .padding(.bottom, 20)
        }
        // An inset, not padding: it follows the pane (and the fold).
        .safeAreaInset(edge: .bottom, spacing: 0) { monthButton }
    }

    private var monthButton: some View {
        HStack(spacing: 10) {
            if !viewModel.isCurrentMonth {
                SolidCircleButton(systemName: "arrow.uturn.backward", label: "Current month") {
                    withAnimation(.smooth(duration: 0.3)) { viewModel.selectCurrentMonth() }
                }
                .transition(.scale.combined(with: .opacity))
            }
            CapsuleButton(verbatim: viewModel.currentMonth.monthYearString(locale: locale).uppercased(with: locale)) {
                viewModel.openMonthPicker()
            }
        }
        .animation(.smooth(duration: 0.3), value: viewModel.isCurrentMonth)
        .readableColumn(maxWidth: 640)
        .padding(.horizontal, 20)
        .padding(.bottom, 10)
    }

    private var emptyState: some View {
        EmptyStateLabel(subtitle: "Create a block to see your trends here.")
    }
}
