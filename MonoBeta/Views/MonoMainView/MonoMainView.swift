import SwiftUI
import SwiftData

struct MonoMainView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Query(sort: \SpendingBlock.order) private var blocks: [SpendingBlock]
    
    @State private var viewModel = MonoMainViewModel()
    
    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                Color(colorScheme == .dark ? .black : Color("F1F1F1"))
                    .ignoresSafeArea(.all)
                
                blocksList
                
                if !viewModel.isEditMode && viewModel.isExpanded {
                    Color.black.opacity(0.4)
                        .ignoresSafeArea()
                        .onTapGesture { viewModel.closeMenu() }
                        .zIndex(1)
                        .transition(.opacity)
                }
                
                if viewModel.showDeleteToast {
                    deleteToastView
                }
                
                if !viewModel.isEditMode {
                    fabMenu
                }
            }
            .toolbar { mainToolbar }
            .alert("Delete All Blocks?", isPresented: $viewModel.showDeleteAllAlert) {
                Button("Cancel", role: .cancel) { }
                Button("Delete All", role: .destructive) { viewModel.deleteAllBlocks(context: modelContext) }
            } message: {
                Text("This will delete all blocks and their history permanently.")
            }
            .fullScreenCover(item: $viewModel.blockToEdit) { EditBlockView(block: $0) }
            .sheet(isPresented: $viewModel.showCreateBlock) { createBlockSheet }
            .sheet(isPresented: $viewModel.showAddExpense) {
                AddExpenseView()
                    .presentationDetents([.fraction(0.6)])
                    .presentationDragIndicator(.visible)
            }
        }
        .onAppear { viewModel.syncBlocks(blocks) }
        .onChange(of: blocks) { _, newBlocks in
            viewModel.syncBlocks(newBlocks)
        }
    }
}

extension MonoMainView {
    
    private var blocksList: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 20) {
                ForEach(viewModel.localBlocks) { block in
                    SpendingCard(
                        block: block,
                        isEditMode: $viewModel.isEditMode,
                        onRemoveCompleted: { viewModel.deleteBlock(block, context: modelContext) },
                        onTapToEdit: { viewModel.blockToEdit = block }
                    )
                    .scaleEffect(viewModel.draggingID == block.id ? 1.05 : 1.0)
                    .shadow(color: viewModel.draggingID == block.id ? .black.opacity(0.4) : .clear, radius: 15, y: 10)
                    .zIndex(viewModel.draggingID == block.id ? 100 : 0)
                    .offset(y: viewModel.visualOffset(for: block))
                    .simultaneousGesture(viewModel.isEditMode ? createDragGesture(for: block) : nil)
                }
            }
            .padding(.top, !viewModel.isEditMode ? 15 : 20)
            .padding(.horizontal, 20)
            .padding(.bottom, 120)
            .animation(.spring(response: 0.5, dampingFraction: 0.8), value: viewModel.isEditMode)
        }
        .scrollDisabled(viewModel.isEditMode)
    }
    
    private var fabMenu: some View {
        HStack {
            Button(action: { viewModel.showTrends = true }) {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.system(size: 20))
                    .frame(width: 56, height: 56)
                    .foregroundStyle(colorScheme == .dark ? .white : .black)
            }
            .glassEffect(.clear.interactive())
            .fullScreenCover(isPresented: $viewModel.showTrends) { TrendsView() }
            
            Spacer()
            
            PlusMenuFAB(
                isExpanded: $viewModel.isExpanded,
                hasBlocks: !viewModel.localBlocks.isEmpty,
                canCreateMore: true,
                onCreateBlock: {
                    viewModel.isExpanded = false
                    viewModel.showCreateBlock = true
                },
                onAddExpense: {
                    viewModel.isExpanded = false
                    viewModel.showAddExpense = true
                }
            )
        }
        .padding(.horizontal, 25)
        .padding(.bottom, 10)
        .zIndex(2)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
    
    private var deleteToastView: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.green)
            
            Text("Deleted")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(.primary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            Capsule()
                .fill(colorScheme == .dark ? Color(white: 0.15) : Color.white)
        )
        .shadow(color: Color.black.opacity(colorScheme == .light ? 0.1 : 0), radius: 10, x: 0, y: 5)
        .padding(.bottom, viewModel.isEditMode ? 40 : 60)
        .zIndex(100)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
    
    private var createBlockSheet: some View {
        CreateBlockView { newBlock in
            viewModel.saveNewBlock(newBlock, context: modelContext)
        }
        .presentationDetents([.fraction(0.5)])
        .presentationDragIndicator(.visible)
    }
    
    @ToolbarContentBuilder
    private var mainToolbar: some ToolbarContent {
        if viewModel.isEditMode {
            ToolbarItem(placement: .topBarLeading) {
                Button(action: { viewModel.showDeleteAllAlert = true }) {
                    Text("Delete All").foregroundColor(.red).font(.system(size: 16, weight: .semibold))
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: { withAnimation { viewModel.isEditMode = false } }) {
                    Text("Done").foregroundColor(.primary).font(.system(size: 16, weight: .bold))
                }
            }
        } else {
            ToolbarItem(placement: .principal) {
                VStack(spacing: 2) {
                    Text("TODAY")
                        .font(.system(size: 16, weight: .bold))
                        .tracking(2)
                        .foregroundColor(viewModel.isExpanded ? .clear : .primary)
                    Text(Date().formatted(.dateTime.day().month().year()))
                        .font(.system(size: 12))
                        .foregroundColor(viewModel.isExpanded ? .clear : .gray)
                }
            }
        }
    }
    
    private func createDragGesture(for block: SpendingBlock) -> some Gesture {
        DragGesture()
            .onChanged { value in
                viewModel.handleDragChange(value: value, for: block)
            }
            .onEnded { _ in
                viewModel.handleDragEnd()
            }
    }
}
