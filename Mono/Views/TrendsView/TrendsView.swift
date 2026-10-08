import SwiftUI
import SwiftData

struct TrendsView: View {
    @Query(sort: \SpendingBlock.order) private var blocks: [SpendingBlock]

    @State private var viewModel = TrendsViewModel()
    
    /// Trends slides in from the left over the main screen, whose top bar stays in place
    /// (title and back button come from `MonoMainView`), so it closes through the parent.
    var onClose: () -> Void

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.monoBackground
                .ignoresSafeArea(.all)

            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 16) {
                    ForEach(blocks) { block in
                        TrendBlockCard(
                            block: block,
                            month: viewModel.currentMonth,
                            isExpanded: viewModel.isExpanded(block.id)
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

            CapsuleButton(title: viewModel.currentMonth.monthYearString().uppercased()) {
                viewModel.showMonthPicker = true
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 10)
        }
        // Off while a chart is open: its horizontal scroll would also read as a close swipe.
        .onHorizontalSwipe(isEnabled: viewModel.expandedBlocks.isEmpty, left: onClose)
        .sheet(isPresented: $viewModel.showMonthPicker) {
            MonthYearPickerSheet(viewModel: viewModel)
                .presentationDetents([.height(340)])
                .presentationDragIndicator(.visible)
        }
    }
}
