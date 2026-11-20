import SwiftUI
import SwiftData

struct MonoMainView: View {
    @Environment(AppDependencies.self) private var dependencies
    @Query(sort: SpendingBlock.displayOrder) private var blocks: [SpendingBlock]
    @AppStorage(AppStorageKeys.mainCurrencies) private var mainCurrenciesRaw: String?
    
    @State private var viewModel: MonoMainViewModel
    @FocusState private var focusedField: ExpenseEntryCard.Field?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    /// The container's aspect and the width it was taken at (spec §8.4.1).
    @State private var isWiderThanTall = false
    @State private var measuredWidth: CGFloat = 0
    @State private var today = Date.now
    /// A vertical bar (iPhone Duo outer display) has no title row, so the card starts higher.
    @State private var isToolbarVertical = false
    /// Built on first use, not in `body`: every re-render would allocate (and discard) a new one. Trends keeps its own for the session.
    @State private var trendsViewModel: TrendsViewModel?
    @State private var blocksViewModel: BlocksViewModel?
    @State private var settingsViewModel: SettingsViewModel?
    /// Screens closed by a widget tap are still animating out; a second tap meanwhile waits too.
    @State private var isClosingScreens = false
    /// Settings opened with blocks: if they're gone on close (Erase All Data), Trends closes too.
    @State private var hadBlocksInSettings = false
    private static let screenCloseDelay: Duration = .milliseconds(450)
    
    init(viewModel: MonoMainViewModel) {
        _viewModel = State(initialValue: viewModel)
    }
    
    var body: some View {
        ZStack {
            Color.monoBackground
                .ignoresSafeArea(.all)
            
            if isTwoPane {
                twoPaneScreen
            } else {
                singleScreen
            }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
            // Only a width change re-decides the layout: rotating or folding always changes it, while the keyboard
            // only takes height, which would make a tall screen "wider", flip the layout and close the keyboard.
            guard size.width != measuredWidth else { return }
            measuredWidth = size.width
            isWiderThanTall = size.width > size.height
        }
        // Unfolding, folding or rotating cross-fades between the layouts.
        .animation(.smooth(duration: 0.3), value: isTwoPane)
        .sheet(item: settingsSheet, onDismiss: {
            // After Erase All Data there's nothing left to show in Trends; with no blocks before, Trends stays.
            if hadBlocksInSettings && blocks.isEmpty { closeTrends() }
        }) { SettingsView(viewModel: $0).privacyCover() }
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
        .onChange(of: mainCurrenciesRaw) { viewModel.syncCurrency() }
        .onChange(of: isTwoPane, initial: true) { _, twoPane in
            // Settings open in the Blocks pane would otherwise pop up again as a sheet.
            if twoPane { enterTwoPane() } else { settingsViewModel = nil }
        }
        .task(id: viewModel.entryRequest) { await openExpenseEntry() }
    }
}

extension MonoMainView {
    
    private var layoutMode: LayoutMode {
        .resolve(isRegularWidth: horizontalSizeClass == .regular, isWiderThanTall: isWiderThanTall, hasBlocks: !blocks.isEmpty)
    }
    
    private var isTwoPane: Bool { layoutMode == .twoPane }
    
    /// The panes keep their view models while two-pane lasts; the overlay and push are closed.
    private func enterTwoPane() {
        focusedField = nil
        prepareTrendsViewModel()
        if blocksViewModel == nil {
            blocksViewModel = makeBlocksViewModel()
        }
        viewModel.enterTwoPane()
    }
    
    private func openTrends() {
        focusedField = nil
        prepareTrendsViewModel()
        withAnimation(.smooth(duration: 0.35)) { viewModel.openTrends() }
    }
    
    /// Kept for the session, so Trends reopens on the month the user picked; the day may have changed off screen.
    private func prepareTrendsViewModel() {
        if let trendsViewModel {
            trendsViewModel.collapseAll()
            trendsViewModel.refreshToday()
        } else {
            trendsViewModel = TrendsViewModel(converter: dependencies.converter)
        }
    }

    private func closeTrends() {
        withAnimation(.smooth(duration: 0.35)) { viewModel.closeTrends() }
    }
    
    private func openSettings() {
        let widgetSync = dependencies.widgetSync
        let eraser = dependencies.eraser
        let dependencies = dependencies
        let settings = SettingsViewModel(
            store: dependencies.settings,
            refreshWidget: { widgetSync?.scheduleRefresh() },
            applyRates: { [trendsViewModel] rates in
                dependencies.applyExchangeRates(rates)
                // Its cached summaries (needs / extra / wants floors) used the old rates.
                trendsViewModel?.refreshToday()
            },
            eraseAllData: { try eraser.eraseAll() },
            didRestore: { [trendsViewModel] in trendsViewModel?.refreshToday() },
            cloudBackup: dependencies.cloudBackup
        )
        hadBlocksInSettings = !blocks.isEmpty
        withAnimation(.smooth(duration: 0.35)) { settingsViewModel = settings }
    }
    
    /// Closes Settings shown in the Blocks pane (two-pane); the sheet closes itself.
    private func closeSettings() {
        withAnimation(.smooth(duration: 0.35)) { settingsViewModel = nil }
    }
    
    /// A sheet only in single mode; two-pane shows Settings in the Blocks pane instead.
    private var settingsSheet: Binding<SettingsViewModel?> {
        Binding(
            get: { isTwoPane ? nil : settingsViewModel },
            set: { settingsViewModel = $0 }
        )
    }

    /// A widget tap: back to the expense entry, with the amount focused once other screens have closed.
    /// Two-pane has no expense entry, so there it only closes Settings.
    private func openExpenseEntry() async {
        guard viewModel.takeEntryRequest() else { return }
        let closesScreens = isClosingScreens || settingsViewModel != nil || viewModel.showBlocks || viewModel.showTrends
        settingsViewModel = nil
        viewModel.showBlocks = false
        if viewModel.showTrends { closeTrends() }
        guard !blocks.isEmpty, !isTwoPane else { return }
        if closesScreens {
            // Focus set while a sheet or push is still closing is lost. A newer tap cancels this wait and takes it over.
            isClosingScreens = true
            do { try await Task.sleep(for: Self.screenCloseDelay) } catch { return }
            isClosingScreens = false
        }
        focusedField = .amount
    }
    
    private func defaultCurrency() -> Currency {
        dependencies.settings.defaultCurrency
    }
    
    private func openBlocks() {
        focusedField = nil
        blocksViewModel = makeBlocksViewModel()
        viewModel.openBlocks()
    }
    
    private func makeBlocksViewModel() -> BlocksViewModel {
        BlocksViewModel(
            repository: dependencies.blocks,
            expenses: dependencies.expenses,
            converter: dependencies.converter,
            defaultCurrency: defaultCurrency
        )
    }
    
    /// Portrait phone: the expense entry (or the create form), Trends as an overlay, Blocks as a push.
    private var singleScreen: some View {
        NavigationStack {
            ZStack {
                Color.monoBackground
                    .ignoresSafeArea(.all)
                
                Group {
                    if blocks.isEmpty {
                        CreateBlockForm(
                            viewModel: viewModel.createBlockViewModel,
                            isCovered: viewModel.showTrends || viewModel.showBlocks
                        )
                            .readableColumn(maxWidth: 480)
                            .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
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
            .readsVerticalToolbar($isToolbarVertical)
            .animation(.smooth(duration: 0.5), value: blocks.isEmpty)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { mainToolbar }
            .navigationDestination(isPresented: $viewModel.showBlocks) {
                if let blocksViewModel {
                    BlocksView(viewModel: blocksViewModel)
                }
            }
        }
    }

    /// Blocks and Trends, each with its own bar. `.split` puts them side by side in a wide container and
    /// stacked in a tall one, so the fold always runs between the panes. Settings opens in the Blocks pane.
    @ViewBuilder
    private var twoPaneScreen: some View {
        if #available(iOS 27.1, *) {
            ArrangementView {
                blocksPane
            } secondary: {
                trendsPane
            }
            .arrangementViewStyle(.split)
            // Sheets and covers open inside their own pane.
            .environment(\.presentsInPane, true)
        } else {
            HStack(spacing: 0) {
                blocksPane
                trendsPane
            }
            .environment(\.presentsInPane, true)
        }
    }
    
    private var blocksPane: some View {
        ZStack {
            if let blocksViewModel {
                NavigationStack {
                    BlocksView(viewModel: blocksViewModel)
                        .toolbar {
                            // Edit mode puts Delete All in the leading spot.
                            if !blocksViewModel.isEditMode {
                                ToolbarItem(placement: .topBarLeading) {
                                    Button("Settings", systemImage: "gearshape", action: openSettings)
                                }
                            }
                        }
                }
                .accessibilityHidden(settingsViewModel != nil)
            }
            
            if let settingsViewModel {
                SettingsView(viewModel: settingsViewModel, onClose: closeSettings)
                    // Same edge as the in-pane block editor.
                    .transition(reduceMotion ? .opacity : .move(edge: .trailing))
                    .zIndex(1)
            }
        }
    }
    
    @ViewBuilder
    private var trendsPane: some View {
        if let trendsViewModel {
            // A bar of its own, like the Blocks pane: same title height and the same scroll edge effect.
            NavigationStack {
                TrendsView(viewModel: trendsViewModel)
                    .navigationBarTitleDisplayMode(.inline)
                    // Fixed at the top like the BLOCKS title, not in a vertical bar.
                    .horizontalBars()
                    .toolbar {
                        ToolbarItem(placement: .principal) {
                            ScreenTitle("TRENDS").accessibilityIdentifier("trendsPaneHeader")
                        }
                    }
            }
        }
    }
    
    private var expenseScreen: some View {
        VStack(spacing: 20) {
            ExpenseEntryCard(
                amountString: $viewModel.amountString,
                expenseName: $viewModel.expenseName,
                currency: $viewModel.currency,
                selectedBlock: viewModel.selectedBlock(in: blocks),
                blocks: blocks,
                focus: $focusedField,
                onSelectBlock: { viewModel.selectBlock($0) },
                allowsCompact: isToolbarVertical
            )
            .onHorizontalSwipe(left: openBlocks, right: openTrends)
            
            SlideToConfirmButton(
                title: "SWIPE TO ADD",
                isEnabled: viewModel.canSave,
                isCompleted: viewModel.showAdded
            ) {
                focusedField = nil
                return viewModel.addExpense(in: blocks)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, isToolbarVertical ? 4 : 17)
        .padding(.bottom, 10)
        .dismissKeyboardOnSwipeDown($focusedField)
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
    
    /// Glass circles in a horizontal bar; system buttons in a vertical bar, which shows only those.
    @ToolbarContentBuilder
    private var mainToolbar: some ToolbarContent {
        // A vertical bar (iPhone Duo outer display) has no TODAY title, so the card takes the height; Trends
        // still gets its title.
        if !isToolbarVertical {
            ToolbarItem(placement: .principal) { morphingTitle }
        } else if viewModel.showTrends {
            ToolbarItem(placement: .principal) { ScreenTitle("TRENDS") }
        }
        
        if viewModel.showTrends {
            TopBarButton("Settings", systemImage: "gearshape", placement: .topBarLeading, usesSystemStyle: isToolbarVertical, action: openSettings)
            TopBarButton("Back", systemImage: "chevron.right", placement: .topBarTrailing, usesSystemStyle: isToolbarVertical) { closeTrends() }
        } else {
            TopBarButton("Trends", systemImage: "chart.line.uptrend.xyaxis", placement: .topBarLeading, usesSystemStyle: isToolbarVertical, action: openTrends)
            TopBarButton("Blocks", systemImage: "rectangle.grid.1x2", placement: .topBarTrailing, usesSystemStyle: isToolbarVertical, action: openBlocks)
        }
    }
    
    private var morphingTitle: some View {
        ZStack {
            todayTitle
                .offset(x: viewModel.showTrends && !reduceMotion ? titleShift : 0)
                .opacity(viewModel.showTrends ? 0 : 1)
            
            ScreenTitle("TRENDS")
                .offset(x: viewModel.showTrends || reduceMotion ? 0 : -titleShift)
                .opacity(viewModel.showTrends ? 1 : 0)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            viewModel.showTrends
                ? Text("Trends")
                : Text("Today, \(today, format: .dateTime.day().month(.wide).year())")
        )
        .accessibilityAddTraits(.isHeader)
    }
}
