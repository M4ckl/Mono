import SwiftUI
import SwiftData

struct MonoMainView: View {
    @Environment(AppDependencies.self) private var dependencies
    @Query(sort: SpendingBlock.displayOrder) private var blocks: [SpendingBlock]
    
    @State private var viewModel: MonoMainViewModel
    @FocusState private var isAmountFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var today = Date.now
    /// Built once per open, not in `body`: every re-render would allocate (and discard) a new one.
    @State private var trendsViewModel: TrendsViewModel?
    @State private var blocksViewModel: BlocksViewModel?
    @State private var settingsViewModel: SettingsViewModel?
    /// Screens closed by a widget tap are still animating out; a second tap meanwhile waits too.
    @State private var isClosingScreens = false
    private static let screenCloseDelay: Duration = .milliseconds(450)
    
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
                        CreateBlockForm(viewModel: viewModel.createBlockViewModel)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    } else {
                        expenseScreen
                            // Opacity only: Liquid Glass doesn't follow a scale transform.
                            .transition(.opacity)
                    }
                }
                .accessibilityHidden(viewModel.showTrends)
                
                if viewModel.showTrends, let trendsViewModel {
                    TrendsView(viewModel: trendsViewModel, onClose: closeTrends)
                        .transition(reduceMotion ? .opacity : .move(edge: .leading))
                        .zIndex(1)
                }
            }
            .animation(.spring(response: 0.6, dampingFraction: 0.85), value: blocks.isEmpty)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { mainToolbar }
            .navigationDestination(isPresented: $viewModel.showBlocks) {
                if let blocksViewModel {
                    BlocksView(viewModel: blocksViewModel)
                }
            }
        }
        .sheet(item: $settingsViewModel) { SettingsView(viewModel: $0).privacyCover() }
        .sensoryFeedback(.success, trigger: viewModel.savedCount)
        .errorAlert($viewModel.errorMessage)
        .onAppear { viewModel.syncSelection(blocks) }
        .onDayChange {
            today = .now
            dependencies.widgetSync?.refreshIfNewDay()
        }
        .onChange(of: blocks) { _, newBlocks in
            viewModel.syncSelection(newBlocks)
        }
        .task(id: viewModel.entryRequest) { await openExpenseEntry() }
    }
}

extension MonoMainView {
    
    private func openTrends() {
        isAmountFocused = false
        trendsViewModel = TrendsViewModel(converter: dependencies.converter)
        withAnimation(.smooth(duration: 0.35)) { viewModel.openTrends() }
    }
    
    private func closeTrends() {
        withAnimation(.smooth(duration: 0.35)) { viewModel.closeTrends() }
    }
    
    private func openSettings() {
        let widgetSync = dependencies.widgetSync
        let eraser = dependencies.eraser
        settingsViewModel = SettingsViewModel(
            store: dependencies.settings,
            refreshWidget: { widgetSync?.scheduleRefresh() },
            eraseAllData: { try eraser.eraseAll() }
        )
    }

    /// A widget tap: back to the expense entry, with the amount focused once other screens have closed.
    private func openExpenseEntry() async {
        guard viewModel.takeEntryRequest() else { return }
        let closesScreens = isClosingScreens || settingsViewModel != nil || viewModel.showBlocks || viewModel.showTrends
        settingsViewModel = nil
        viewModel.showBlocks = false
        if viewModel.showTrends { closeTrends() }
        guard !blocks.isEmpty else { return }
        if closesScreens {
            // Focus set while a sheet or push is still closing is lost. A newer tap cancels this wait and takes it over.
            isClosingScreens = true
            do { try await Task.sleep(for: Self.screenCloseDelay) } catch { return }
            isClosingScreens = false
        }
        isAmountFocused = true
    }
    
    private func defaultCurrency() -> Currency {
        dependencies.settings.defaultCurrency
    }
    
    private func openBlocks() {
        isAmountFocused = false
        blocksViewModel = BlocksViewModel(
            repository: dependencies.blocks,
            expenses: dependencies.expenses,
            converter: dependencies.converter,
            defaultCurrency: defaultCurrency
        )
        viewModel.openBlocks()
    }

    private var expenseScreen: some View {
        VStack(spacing: 20) {
            ExpenseEntryCard(
                amountString: $viewModel.amountString,
                expenseName: $viewModel.expenseName,
                currency: $viewModel.currency,
                selectedBlock: viewModel.selectedBlock(in: blocks),
                blocks: blocks,
                amountFocused: $isAmountFocused,
                nameSuggestions: { viewModel.nameSuggestions(matching: $0, in: blocks) },
                onSelectBlock: { viewModel.selectBlock($0) },
                onSelectSuggestion: { viewModel.applySuggestion($0) }
            )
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
                .scaledFont(size: 16, weight: .bold)
                .tracking(2)
                .foregroundStyle(.primary)
            Text(today, format: .dateTime.day().month().year())
                .scaledFont(size: 12)
                .foregroundStyle(.secondary)
        }
    }
    
    @ToolbarContentBuilder
    private var mainToolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            if viewModel.showTrends {
                GlassCircleButton(systemName: "gearshape", label: "Settings", action: openSettings)
            } else {
                GlassCircleButton(systemName: "chart.line.uptrend.xyaxis", label: "Trends", action: openTrends)
            }
        }
        .sharedBackgroundVisibility(.hidden)
        
        ToolbarItem(placement: .principal) {
            ZStack {
                todayTitle
                    .offset(x: viewModel.showTrends && !reduceMotion ? titleShift : 0)
                    .opacity(viewModel.showTrends ? 0 : 1)
                
                Text("TRENDS")
                    .scaledFont(size: 16, weight: .bold)
                    .tracking(2)
                    .foregroundStyle(.primary)
                    .offset(x: viewModel.showTrends || reduceMotion ? 0 : -titleShift)
                    .opacity(viewModel.showTrends ? 1 : 0)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
                viewModel.showTrends
                    ? Text("Trends")
                    : Text("Today, \(today.formatted(date: .long, time: .omitted))")
            )
        }
        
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
