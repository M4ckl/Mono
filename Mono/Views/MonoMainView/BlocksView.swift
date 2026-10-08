import SwiftUI
import SwiftData

struct BlocksView: View {
    @Environment(AppDependencies.self) private var dependencies
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \SpendingBlock.order) private var blocks: [SpendingBlock]
    
    @State private var viewModel: BlocksViewModel
    @State private var dragOffset: CGFloat = 0
    
    private let cardStride: CGFloat = 160
    
    init(viewModel: BlocksViewModel) {
        _viewModel = State(initialValue: viewModel)
    }
    
    var body: some View {
        screen
            .navigationTitle("BLOCKS")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
            .toolbar { editToolbar }
            // The hidden system back button also disables the edge swipe-back, so swipe right pops here.
            .onHorizontalSwipe(isEnabled: !viewModel.isEditMode, right: { dismiss() })
            .alert("Delete All Blocks?", isPresented: $viewModel.showDeleteAllAlert) {
                Button("Cancel", role: .cancel) { }
                Button("Delete All", role: .destructive) {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { viewModel.deleteAllBlocks() }
                }
            } message: {
                Text("This will delete all blocks and their history permanently.")
            }
            .fullScreenCover(item: $viewModel.blockToEdit, content: editView)
            .sheet(isPresented: $viewModel.showCreateBlock) {
                CreateBlockView { viewModel.createBlock(name: $0, currency: $1) }
                    .presentationDetents([.height(200)])
                    .presentationDragIndicator(.visible)
            }
            .onAppear { viewModel.syncBlocks(blocks) }
            .onChange(of: blocks) { _, newBlocks in viewModel.syncBlocks(newBlocks) }
    }
}

extension BlocksView {
    
    private var screen: some View {
        ZStack(alignment: .bottom) {
            Color.monoBackground
                .ignoresSafeArea()
            
            blocksList
            
            if viewModel.showDeleteToast {
                deleteToastView
            }
            
            if !viewModel.isEditMode && !viewModel.showCreateBlock {
                VStack(spacing: 12) {
                    CapsuleButton(title: "ADD BLOCK") { viewModel.showCreateBlock = true }

                    if let url = AppLinks.privacyPolicy {
                        Link("Privacy Policy", destination: url)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 10)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(), value: viewModel.showDeleteToast)
        .animation(.smooth(duration: 0.3), value: viewModel.showCreateBlock)
    }
    
    private func editView(for block: SpendingBlock) -> some View {
        EditBlockView(viewModel: EditBlockViewModel(
            block: block,
            repository: dependencies.blocks,
            expenses: dependencies.expenses,
            converter: dependencies.converter
        ))
    }
    
    private var blocksList: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 20) {
                ForEach(displayedBlocks) { block in
                    let isDragged = viewModel.draggingID == block.id
                    
                    SpendingCard(
                        block: block,
                        isEditMode: $viewModel.isEditMode,
                        onRemoveCompleted: {
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { viewModel.deleteBlock(block) }
                        },
                        onTapToEdit: { viewModel.blockToEdit = block }
                    )
                    .scaleEffect(isDragged ? 1.05 : 1.0)
                    .shadow(color: isDragged ? .black.opacity(0.4) : .clear, radius: 15, y: 10)
                    .zIndex(isDragged ? 100 : 0)
                    .offset(y: isDragged ? dragOffset : CGFloat(viewModel.shift(for: block)) * cardStride)
                    .simultaneousGesture(viewModel.isEditMode ? dragGesture(for: block) : nil)
                    .accessibilityActions {
                        if viewModel.isEditMode {
                            Button("Move up") { move(block, by: -1) }
                            Button("Move down") { move(block, by: 1) }
                        }
                    }
                }
            }
            .padding(.top, 15)
            .padding(.horizontal, 20)
            .padding(.bottom, 150)
        }
        .scrollDisabled(viewModel.isEditMode)
        .sensoryFeedback(.impact(weight: .light), trigger: viewModel.draggingID) { (old: UUID?, new: UUID?) in
            old == nil && new != nil
        }
        .sensoryFeedback(.impact(flexibility: .rigid), trigger: viewModel.draggedCurrentIndex) { (old: Int?, new: Int?) in
            old != nil && new != nil
        }
    }
    
    /// `localBlocks` is filled in `onAppear`; outside edit mode the query result is the same list,
    /// so the first frame of the push isn't empty.
    private var displayedBlocks: [SpendingBlock] {
        viewModel.isEditMode || viewModel.draggingID != nil ? viewModel.localBlocks : blocks
    }
    
    private func move(_ block: SpendingBlock, by offset: Int) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { viewModel.move(block, by: offset) }
    }
    
    private var deleteToastView: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            Text("Deleted").font(.system(size: 14, weight: .medium))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .glassEffect(.regular, in: .capsule)
        .padding(.bottom, viewModel.isEditMode ? 40 : 130)
        .zIndex(100)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
    
    @ToolbarContentBuilder
    private var editToolbar: some ToolbarContent {
        if viewModel.isEditMode {
            ToolbarItem(placement: .topBarLeading) {
                Button(action: { viewModel.showDeleteAllAlert = true }) {
                    Text("Delete All").foregroundStyle(.red).font(.system(size: 16, weight: .semibold))
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: { withAnimation { viewModel.endEditMode(with: blocks) } }) {
                    Text("Done").foregroundStyle(.primary).font(.system(size: 16, weight: .bold))
                }
            }
        } else {
            ToolbarItem(placement: .topBarLeading) {
                GlassCircleButton(systemName: "chevron.left", label: "Back") { dismiss() }
            }
            .sharedBackgroundVisibility(.hidden)
        }
    }
    
    private func dragGesture(for block: SpendingBlock) -> some Gesture {
        DragGesture()
            .onChanged { value in
                viewModel.beginDrag(block)
                dragOffset = value.translation.height
                
                guard let orig = viewModel.draggedOriginalIndex else { return }
                let target = orig + Int((dragOffset / cardStride).rounded())
                if target != viewModel.draggedCurrentIndex {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        viewModel.updateDrag(toIndex: target)
                    }
                }
            }
            .onEnded { _ in
                withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                    viewModel.endDrag()
                    dragOffset = 0
                }
            }
    }
}
