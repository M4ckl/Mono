import SwiftUI
import SwiftData

struct BlocksView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.presentsInPane) private var presentsInPane
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: SpendingBlock.displayOrder) private var blocks: [SpendingBlock]
    
    @State private var viewModel: BlocksViewModel
    /// Measured per card: a wrapped amount or Dynamic Type makes cards differ in height.
    @State private var cardHeights: [UUID: CGFloat] = [:]
    @State private var today = Date.now
    /// The create sheet's fixed detent grows with Dynamic Type so the form isn't clipped.
    @ScaledMetric private var createSheetHeight: CGFloat = 200
    @State private var paneEditor: EditBlockViewModel?
    /// iPhone Duo's vertical bar shows only system buttons.
    @State private var isToolbarVertical = false
    /// Matches `CapsuleButton`'s scaled height (70, capped at 110), so the list and toast clear the ADD BLOCK button.
    @ScaledMetric private var addButtonHeight: CGFloat = 70
    
    private let cardSpacing: CGFloat = 20
    
    /// Button height + its bottom padding (10) + the gap above it.
    private var addButtonClearance: CGFloat { min(addButtonHeight, 110) + 10 }
    
    init(viewModel: BlocksViewModel) {
        _viewModel = State(initialValue: viewModel)
    }
    
    var body: some View {
        screen
            .navigationTitle("BLOCKS")
            .navigationBarTitleDisplayMode(.inline)
            // Its own glass Back on a horizontal bar; the system one in a vertical bar or a pane.
            .navigationBarBackButtonHidden(viewModel.isEditMode || !usesSystemBar)
            .readsVerticalToolbar($isToolbarVertical)
            .toolbar { editToolbar }
            // A pane root has nothing to go back to.
            .onHorizontalSwipe(isEnabled: !viewModel.isEditMode && !presentsInPane, right: { dismiss() })
            .alert("Delete All Blocks?", isPresented: $viewModel.showDeleteAllAlert) {
                Button("Cancel", role: .cancel) { }
                Button("Delete All", role: .destructive) {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { viewModel.deleteAllBlocks() }
                }
            } message: {
                Text("This will delete all blocks and their history permanently.")
            }
            .errorAlert($viewModel.errorMessage)
            .sensoryFeedback(.success, trigger: viewModel.savedCount)
            // A cover over the whole screen in single mode; in a pane it's pushed, so it gets a back button and
            // stays in the pane.
            .fullScreenCover(item: presentsInPane ? .constant(nil) : $viewModel.editor) { editor in
                EditBlockView(viewModel: editor, onSaved: { viewModel.blockSaved() })
                    .privacyCover()
            }
            .navigationDestination(isPresented: paneEditorShown) {
                // Falls back to the last editor: `viewModel.editor` is cleared as the pop starts, which would blank the
                // screen while it slides out.
                if let editor = viewModel.editor ?? paneEditor {
                    EditBlockView(viewModel: editor, onSaved: { viewModel.blockSaved() })
                }
            }
            .onChange(of: viewModel.editor?.id) {
                if let editor = viewModel.editor { paneEditor = editor }
            }
            // One detent: with `.large` the sheet jumps to full height when the name field's keyboard opens.
            .paneSheet(isPresented: $viewModel.showCreateBlock, detents: [.height(createSheetHeight)]) {
                CreateBlockView(viewModel: viewModel.makeCreateBlockViewModel())
            }
            .onAppear { viewModel.syncBlocks(blocks) }
            .onDayChange { today = .now }
            .onChange(of: blocks) { _, newBlocks in viewModel.syncBlocks(newBlocks) }
            .onChange(of: scenePhase) { _, phase in
                if phase != .active { cancelDrag() }
            }
            .onChange(of: viewModel.showDeleteToast) { _, shown in
                if shown { AccessibilityNotification.Announcement(String(localized: "Deleted")).post() }
            }
    }
}

extension BlocksView {
    
    private var screen: some View {
        ZStack(alignment: .bottom) {
            Color.monoBackground
                .ignoresSafeArea()
            
            if displayedBlocks.isEmpty && !viewModel.isEditMode {
                emptyState
            } else {
                blocksList
            }
            
            if viewModel.showDeleteToast {
                deleteToastView
            }
            
            if !viewModel.isEditMode && !viewModel.showCreateBlock {
                CapsuleButton(title: "ADD BLOCK") { viewModel.startCreatingBlock() }
                .padding(.horizontal, 20)
                .padding(.bottom, 10)
                .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(), value: viewModel.showDeleteToast)
        .animation(.smooth(duration: 0.3), value: viewModel.showCreateBlock)
    }
    
    private var blocksList: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: cardSpacing) {
                ForEach(Array(displayedBlocks.enumerated()), id: \.element.id) { index, block in
                    let id = block.id
                    
                    DraggableRow(
                        isDragged: viewModel.draggingID == id,
                        restingOffset: CGFloat(viewModel.shift(at: index)) * draggedStride,
                        isDragEnabled: viewModel.isEditMode,
                        onDragChanged: { dragChanged(block, offset: $0) },
                        onDragEnded: { dragEnded(block) }
                    ) {
                        SpendingCard(
                            block: block,
                            today: today,
                            isEditMode: viewModel.isEditMode,
                            onEnterEditMode: { viewModel.enterEditMode() },
                            onRemoveCompleted: {
                                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { viewModel.deleteBlock(block) }
                            },
                            onTapToEdit: { viewModel.edit(block) }
                        )
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { cardHeights[id] = $0 }
                    }
                    .zIndex(viewModel.draggingID == id ? 100 : 0)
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
            .padding(.bottom, addButtonClearance + 70)
            .readableColumn(maxWidth: 600)
        }
        .scrollDisabled(viewModel.isEditMode)
        .sensoryFeedback(.impact(weight: .light), trigger: viewModel.draggingID) { (old: UUID?, new: UUID?) in
            old == nil && new != nil
        }
        .sensoryFeedback(.impact(flexibility: .rigid), trigger: viewModel.draggedCurrentIndex) { (old: Int?, new: Int?) in
            old != nil && new != nil
        }
    }
    
    /// The query result outside edit mode, so the first frame of the push isn't empty.
    private var displayedBlocks: [SpendingBlock] {
        viewModel.isEditMode || viewModel.draggingID != nil ? viewModel.localBlocks : blocks
    }
    
    private func move(_ block: SpendingBlock, by offset: Int) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { viewModel.move(block, by: offset) }
    }
    
    /// A drag interrupted by the system never gets `onEnded`; dropping it lets syncing resume.
    private func cancelDrag() {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) { viewModel.cancelDrag() }
    }
    
    /// How far the other cards move aside: the dragged card's height + spacing.
    private var draggedStride: CGFloat {
        guard let id = viewModel.draggingID else { return 0 }
        return (cardHeights[id] ?? 0) + cardSpacing
    }
    
    private var emptyState: some View {
        EmptyStateLabel(subtitle: "Add a block to start tracking your spending.")
    }
    
    private var deleteToastView: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                .accessibilityHidden(true)
            Text("Deleted").scaledFont(size: 14, weight: .medium)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .secondaryBlock(cornerRadius: 22)
        .padding(.bottom, viewModel.isEditMode ? 40 : addButtonClearance + 50)
        .zIndex(100)
        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
    }
    
    private var usesSystemBar: Bool { isToolbarVertical || presentsInPane }
    
    /// Outside edit mode: the glass Back, or the system one (first in a vertical bar, keeps the edge swipe).
    @ToolbarContentBuilder
    private var editToolbar: some ToolbarContent {
        // Same title style as TRENDS and SETTINGS, so the two panes match.
        ToolbarItem(placement: .principal) {
            ScreenTitle("BLOCKS")
        }
        if viewModel.isEditMode {
            ToolbarItem(placement: .topBarLeading) {
                Button("Delete All", systemImage: "trash", role: .destructive) { viewModel.requestDeleteAll() }
            }
            ToolbarItem(placement: .pinnedTrailing) {
                Button("Done", systemImage: "checkmark") { withAnimation { viewModel.endEditMode(with: blocks) } }
            }
        } else if !usesSystemBar {
            TopBarButton("Back", systemImage: "chevron.left", placement: .topBarLeading, usesSystemStyle: false) { dismiss() }
        }
    }
    
    private var paneEditorShown: Binding<Bool> {
        Binding(
            get: { presentsInPane && viewModel.editor != nil },
            set: { if !$0 { viewModel.editor = nil } }
        )
    }
    
    /// `false` when another card is already being dragged.
    private func dragChanged(_ block: SpendingBlock, offset: CGFloat) -> Bool {
        guard viewModel.draggingID == nil || viewModel.draggingID == block.id else { return false }
        viewModel.beginDrag(block)
        guard let original = viewModel.draggedOriginalIndex else { return false }
        let target = targetIndex(from: original, offset: offset)
        if target != viewModel.draggedCurrentIndex {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { viewModel.updateDrag(toIndex: target) }
        }
        return true
    }
    
    private func dragEnded(_ block: SpendingBlock) {
        guard viewModel.draggingID == block.id else { return }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) { viewModel.endDrag() }
    }
    
    /// Walks past each neighbour once the drag covers half of it, using the measured heights.
    private func targetIndex(from original: Int, offset: CGFloat) -> Int {
        let blocks = viewModel.localBlocks
        let step = offset > 0 ? 1 : -1
        var index = original
        var travelled: CGFloat = 0
        while blocks.indices.contains(index + step) {
            let next = (cardHeights[blocks[index + step].id] ?? 0) + cardSpacing
            guard abs(offset) > travelled + next / 2 else { break }
            travelled += next
            index += step
        }
        return index
    }
}

/// Owns the drag offset, so a drag frame re-renders only the dragged row, not the whole list.
private struct DraggableRow<Content: View>: View {
    let isDragged: Bool
    let restingOffset: CGFloat
    let isDragEnabled: Bool
    let onDragChanged: (CGFloat) -> Bool
    let onDragEnded: () -> Void
    @ViewBuilder let content: Content
    
    @State private var dragOffset: CGFloat = 0
    
    var body: some View {
        content
            .scaleEffect(isDragged ? 1.05 : 1.0)
            .shadow(color: isDragged ? .black.opacity(0.4) : .clear, radius: 15, y: 10)
            .offset(y: isDragged ? dragOffset : restingOffset)
            .simultaneousGesture(isDragEnabled ? drag : nil)
            .onChange(of: isDragged) { _, dragged in
                if !dragged { withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) { dragOffset = 0 } }
            }
    }
    
    private var drag: some Gesture {
        DragGesture()
            .onChanged { value in
                if onDragChanged(value.translation.height) { dragOffset = value.translation.height }
            }
            .onEnded { _ in onDragEnded() }
    }
}
