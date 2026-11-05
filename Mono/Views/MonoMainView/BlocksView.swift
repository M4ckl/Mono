import SwiftUI
import UIKit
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
    
    @State private var scrollPosition = ScrollPosition()
    /// Not observed: updated every scroll frame without re-rendering the list.
    @State private var scrollMetrics = ScrollMetrics()
    /// How far the list auto-scrolled since the drag began; the dragged card moves with it to stay under the finger.
    @State private var dragScrollOffset: CGFloat = 0
    @State private var autoScrollTask: Task<Void, Never>?
    
    private let cardSpacing: CGFloat = 20
    private static let scrollSpace = "blocksScroll"
    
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
        .animation(.smooth(duration: 0.35), value: viewModel.showDeleteToast)
        .animation(.smooth(duration: 0.3), value: viewModel.showCreateBlock)
        // A widget tap can close Blocks mid-drag: the auto-scroll loop would otherwise run on.
        .onDisappear { stopAutoScroll() }
    }
    
    private var blocksList: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: cardSpacing) {
                ForEach(Array(displayedBlocks.enumerated()), id: \.element.id) { index, block in
                    let id = block.id
                    
                    DraggableRow(
                        isDragged: viewModel.draggingID == id,
                        restingOffset: CGFloat(viewModel.shift(at: index)) * draggedStride,
                        scrollOffset: viewModel.draggingID == id ? dragScrollOffset : 0,
                        coordinateSpace: .named(Self.scrollSpace),
                        onDragChanged: { dragChanged(block, translation: $0, fingerY: $1) },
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
        .coordinateSpace(.named(Self.scrollSpace))
        .scrollPosition($scrollPosition)
        // The dragged card drives the list (auto-scroll at the edges), so the finger doesn't scroll it too.
        .scrollDisabled(viewModel.draggingID != nil)
        .onScrollGeometryChange(for: ScrollMetrics.Geometry.self) { geometry in
            ScrollMetrics.Geometry(
                offset: geometry.contentOffset.y + geometry.contentInsets.top,
                maxOffset: max(0, geometry.contentSize.height + geometry.contentInsets.top
                    + geometry.contentInsets.bottom - geometry.containerSize.height),
                visibleTop: geometry.contentInsets.top,
                visibleBottom: geometry.containerSize.height - geometry.contentInsets.bottom
            )
        } action: { _, geometry in
            scrollGeometryChanged(geometry)
        }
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
        withAnimation(.spring(duration: 0.35, bounce: 0.12)) { viewModel.move(block, by: offset) }
    }
    
    /// A drag interrupted by the system never gets `onEnded`; dropping it lets syncing resume.
    private func cancelDrag() {
        stopAutoScroll()
        withAnimation(.spring(duration: 0.4, bounce: 0.15)) { viewModel.cancelDrag() }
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
                Button("Done", systemImage: "checkmark") { withAnimation(.smooth(duration: 0.35)) { viewModel.endEditMode(with: blocks) } }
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
    
    /// Called once the long press lands (zero translation) and on every move. `false` when another card is
    /// already being dragged. A long press outside edit mode enters it and keeps dragging.
    private func dragChanged(_ block: SpendingBlock, translation: CGFloat, fingerY: CGFloat) -> Bool {
        guard viewModel.draggingID == nil || viewModel.draggingID == block.id else { return false }
        if viewModel.draggingID == nil {
            dragScrollOffset = 0
            scrollMetrics.dragStartOffset = scrollMetrics.geometry.offset
            if !viewModel.isEditMode {
                withAnimation(.spring(duration: 0.45, bounce: 0.2)) { viewModel.enterEditMode() }
            }
        }
        viewModel.beginDrag(block)
        guard viewModel.draggingID == block.id else { return false }
        scrollMetrics.translation = translation
        scrollMetrics.fingerY = fingerY
        retarget()
        startAutoScrollIfNeeded()
        return true
    }
    
    private func dragEnded(_ block: SpendingBlock) {
        guard viewModel.draggingID == block.id else { return }
        stopAutoScroll()
        withAnimation(.spring(duration: 0.4, bounce: 0.15)) { viewModel.endDrag() }
    }
    
    /// Moves the drop slot to where the card is now: finger travel + how far the list scrolled under it.
    private func retarget() {
        guard let original = viewModel.draggedOriginalIndex else { return }
        let target = targetIndex(from: original, offset: scrollMetrics.translation + dragScrollOffset)
        if target != viewModel.draggedCurrentIndex {
            withAnimation(.spring(duration: 0.35, bounce: 0.12)) { viewModel.updateDrag(toIndex: target) }
        }
    }
    
    private func scrollGeometryChanged(_ geometry: ScrollMetrics.Geometry) {
        scrollMetrics.geometry = geometry
        guard viewModel.draggingID != nil, let start = scrollMetrics.dragStartOffset else { return }
        dragScrollOffset = geometry.offset - start
        retarget()
    }
    
    /// Scrolls while the finger holds the card near the top or bottom edge, faster the closer it gets.
    private func startAutoScrollIfNeeded() {
        guard autoScrollTask == nil, scrollMetrics.autoScrollStep != 0 else { return }
        autoScrollTask = Task {
            while viewModel.draggingID != nil {
                let geometry = scrollMetrics.geometry
                let target = min(max(geometry.offset + scrollMetrics.autoScrollStep, 0), geometry.maxOffset)
                guard target != geometry.offset else { break }
                scrollPosition.scrollTo(y: target)
                do { try await Task.sleep(for: .milliseconds(16)) } catch { return }
            }
            autoScrollTask = nil
        }
    }
    
    private func stopAutoScroll() {
        autoScrollTask?.cancel()
        autoScrollTask = nil
        scrollMetrics.dragStartOffset = nil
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

/// Where the list is scrolled and where the finger is during a drag. A plain class: written every scroll frame
/// without invalidating `BlocksView`.
private final class ScrollMetrics {
    struct Geometry: Equatable {
        /// 0 at the top of the content, in `ScrollPosition.scrollTo(y:)` terms.
        var offset: CGFloat = 0
        var maxOffset: CGFloat = 0
        var visibleTop: CGFloat = 0
        var visibleBottom: CGFloat = 0
    }
    
    var geometry = Geometry()
    var dragStartOffset: CGFloat?
    var translation: CGFloat = 0
    /// In the scroll view's coordinate space.
    var fingerY: CGFloat = 0
    
    private let edgeZone: CGFloat = 80
    private let maxStep: CGFloat = 14
    
    /// Points per frame: negative near the top edge, positive near the bottom, 0 elsewhere.
    var autoScrollStep: CGFloat {
        let fromTop = fingerY - geometry.visibleTop
        let fromBottom = geometry.visibleBottom - fingerY
        if fromTop < edgeZone { return -maxStep * min(1, (edgeZone - fromTop) / edgeZone) }
        if fromBottom < edgeZone { return maxStep * min(1, (edgeZone - fromBottom) / edgeZone) }
        return 0
    }
}

/// Owns the drag offset, so a drag frame re-renders only the dragged row, not the whole list.
/// The drag starts after a long press, so a plain swipe still scrolls the list.
private struct DraggableRow<Content: View>: View {
    let isDragged: Bool
    let restingOffset: CGFloat
    /// Auto-scroll since the drag began, added so the card stays under the finger.
    let scrollOffset: CGFloat
    let coordinateSpace: NamedCoordinateSpace
    /// Translation and finger y in `coordinateSpace`.
    let onDragChanged: (CGFloat, CGFloat) -> Bool
    let onDragEnded: () -> Void
    @ViewBuilder let content: Content
    
    @State private var dragOffset: CGFloat = 0
    
    var body: some View {
        content
            .scaleEffect(isDragged ? 1.05 : 1.0)
            .shadow(color: isDragged ? .black.opacity(0.4) : .clear, radius: 15, y: 10)
            .offset(y: isDragged ? dragOffset + scrollOffset : restingOffset)
            .gesture(
                LongPressDrag(
                    coordinateSpace: coordinateSpace,
                    onChanged: { translation, fingerY in
                        if onDragChanged(translation, fingerY) { dragOffset = translation }
                    },
                    onEnded: onDragEnded
                )
            )
            .onChange(of: isDragged) { _, dragged in
                if !dragged { withAnimation(.spring(duration: 0.4, bounce: 0.15)) { dragOffset = 0 } }
            }
    }
}

/// A UIKit long press that keeps tracking the finger. A SwiftUI long press + drag on every row blocked the
/// scroll view's pan; this one fails on movement before 0.5 s, so the list scrolls, and recognizes alongside
/// other gestures (`SpendingCard`'s long press, the pan, which `scrollDisabled` then cancels).
private struct LongPressDrag: UIGestureRecognizerRepresentable {
    let coordinateSpace: NamedCoordinateSpace
    let onChanged: (CGFloat, CGFloat) -> Void
    let onEnded: () -> Void
    
    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }
    
    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        // Matches `SpendingCard`'s long press, which enters edit mode at the same moment.
        let recognizer = UILongPressGestureRecognizer()
        recognizer.minimumPressDuration = 0.5
        recognizer.delegate = context.coordinator
        return recognizer
    }
    
    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        let y = context.converter.location(in: coordinateSpace).y
        switch recognizer.state {
        case .began:
            context.coordinator.startY = y
            onChanged(0, y)
        case .changed:
            onChanged(y - context.coordinator.startY, y)
        case .ended, .cancelled:
            onEnded()
        default:
            break
        }
    }
    
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var startY: CGFloat = 0
        
        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            true
        }
    }
}
