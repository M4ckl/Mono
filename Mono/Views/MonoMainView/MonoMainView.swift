import SwiftUI
import SwiftData

struct MonoMainView: View {
    @Environment(AppDependencies.self) private var dependencies
    @Query(sort: \SpendingBlock.order) private var blocks: [SpendingBlock]
    
    @State private var viewModel: MonoMainViewModel
    @FocusState private var isAmountFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    init(viewModel: MonoMainViewModel) {
        _viewModel = State(initialValue: viewModel)
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color.monoBackground
                    .ignoresSafeArea(.all)
                
                Group {
                    if blocks.isEmpty {
                        CreateBlockForm { viewModel.createBlock(name: $0, currency: $1) }
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    } else {
                        expenseScreen
                            // Opacity only: Liquid Glass doesn't follow a scale transform.
                        .transition(.opacity)
                    }
                }
                .accessibilityHidden(viewModel.showTrends)
                
                // Like a push, but from the left: only the content slides, the top bar stays and
                // its items morph (Blocks button -> back button, TODAY -> TRENDS).
                if viewModel.showTrends {
                    TrendsView(onClose: closeTrends)
                        .transition(reduceMotion ? .opacity : .move(edge: .leading))
                        .zIndex(1)
                }
            }
            .animation(.spring(response: 0.6, dampingFraction: 0.85), value: blocks.isEmpty)
            // Inline like Blocks: the default bar reserves 52pt for a large title, which pushed
            // the Trends content lower than the Blocks list.
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { mainToolbar }
            .navigationDestination(isPresented: $viewModel.showBlocks) {
                BlocksView(viewModel: BlocksViewModel(repository: dependencies.blocks))
            }
        }
        .sensoryFeedback(.success, trigger: viewModel.savedCount)
        .onAppear { viewModel.syncSelection(blocks) }
        .onChange(of: blocks) { _, newBlocks in
            viewModel.syncSelection(newBlocks)
        }
    }
}

extension MonoMainView {
    
    private func openTrends() {
        guard !viewModel.showBlocks else { return }
        isAmountFocused = false
        withAnimation(.smooth(duration: 0.35)) { viewModel.showTrends = true }
    }
    
    private func closeTrends() {
        withAnimation(.smooth(duration: 0.35)) { viewModel.showTrends = false }
    }
    
    private func openBlocks() {
        guard !viewModel.showTrends else { return }
        isAmountFocused = false
        viewModel.showBlocks = true
    }

    private var expenseScreen: some View {
        VStack(spacing: 20) {
            ExpenseEntryCard(
                amountString: $viewModel.amountString,
                currency: $viewModel.currency,
                selectedBlock: viewModel.selectedBlock(in: blocks),
                blocks: blocks,
                amountFocused: $isAmountFocused,
                onSelectBlock: { viewModel.selectBlock($0) }
            )
            // Only on the card: the slide button below owns rightward drags.
            .onHorizontalSwipe(left: openBlocks, right: openTrends)
            
            SlideToConfirmButton(
                title: "SWIPE TO ADD",
                isEnabled: viewModel.canSave,
                isCompleted: viewModel.showAdded
            ) {
                isAmountFocused = false
                return viewModel.addExpense(in: blocks)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 17)
        .padding(.bottom, 10)
        .dismissKeyboardOnSwipeDown($isAmountFocused)
    }
    
    private var titleShift: CGFloat { 120 }
    
    private var todayTitle: some View {
        VStack(spacing: 2) {
            Text("TODAY")
                .font(.system(size: 16, weight: .bold))
                .tracking(2)
                .foregroundStyle(.primary)
            TimelineView(.everyMinute) { context in
                Text(context.date.formatted(.dateTime.day().month().year()))
                    .font(.system(size: 12))
                    .foregroundStyle(.gray)
            }
        }
    }
    
    @ToolbarContentBuilder
    private var mainToolbar: some ToolbarContent {
        if !viewModel.showTrends {
            ToolbarItem(placement: .topBarLeading) {
                GlassCircleButton(systemName: "chart.line.uptrend.xyaxis", label: "Trends", action: openTrends)
            }
            .sharedBackgroundVisibility(.hidden)
        }
        
        // A mirrored push: TODAY slides out to the right while TRENDS arrives from the left.
        ToolbarItem(placement: .principal) {
            ZStack {
                todayTitle
                    .offset(x: viewModel.showTrends && !reduceMotion ? titleShift : 0)
                    .opacity(viewModel.showTrends ? 0 : 1)
                
                Text("TRENDS")
                    .font(.system(size: 16, weight: .bold))
                    .tracking(2)
                    .foregroundStyle(.primary)
                    .offset(x: viewModel.showTrends || reduceMotion ? 0 : -titleShift)
                    .opacity(viewModel.showTrends ? 1 : 0)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(viewModel.showTrends ? "Trends" : "Today")
        }
        
        // One item for both states, so the Blocks button morphs into the Trends back button.
        ToolbarItem(placement: .topBarTrailing) {
            if viewModel.showTrends {
                GlassCircleButton(systemName: "chevron.right", label: "Back") { closeTrends() }
            } else {
                GlassCircleButton(systemName: "rectangle.grid.1x2", label: "Blocks", action: openBlocks)
            }
        }
        .sharedBackgroundVisibility(.hidden)
    }
}
