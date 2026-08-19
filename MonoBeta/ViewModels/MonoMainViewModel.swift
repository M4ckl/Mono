import SwiftUI
import SwiftData

@Observable
final class MonoMainViewModel {
    
    var localBlocks: [SpendingBlock] = []
    var isExpanded = false
    var isEditMode = false
    var blockToEdit: SpendingBlock? = nil
    
    var showCreateBlock = false
    var showAddExpense = false
    var showTrends = false
    var showDeleteToast = false
    var showDeleteAllAlert = false
    
    var draggingID: UUID? = nil
    var dragOffset: CGFloat = 0
    var draggedOriginalIndex: Int? = nil
    var draggedCurrentIndex: Int? = nil
    let cardStride: CGFloat = 160
    
    func syncBlocks(_ newBlocks: [SpendingBlock]) {
        if draggingID == nil && !isEditMode {
            localBlocks = newBlocks
        }
    }
    
    func closeMenu() {
        withAnimation(.spring()) { isExpanded = false }
    }
    
    func saveNewBlock(_ block: SpendingBlock, context: ModelContext) {
        block.order = localBlocks.count
        context.insert(block)
    }
    
    func deleteBlock(_ block: SpendingBlock, context: ModelContext) {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            if let index = localBlocks.firstIndex(of: block) {
                localBlocks.remove(at: index)
            }
        }
        
        context.delete(block)
        
        withAnimation(.spring()) { showDeleteToast = true }
        if localBlocks.isEmpty {
            withAnimation { isEditMode = false }
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            withAnimation { self.showDeleteToast = false }
        }
    }
    
    func deleteAllBlocks(context: ModelContext) {
        for block in localBlocks {
            context.delete(block)
        }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            localBlocks.removeAll()
            isEditMode = false
        }
    }
    
    func handleDragChange(value: DragGesture.Value, for block: SpendingBlock) {
        if draggingID == nil {
            draggingID = block.id
            draggedOriginalIndex = localBlocks.firstIndex(of: block)
            draggedCurrentIndex = draggedOriginalIndex
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
        
        dragOffset = value.translation.height
        
        guard let orig = draggedOriginalIndex else { return }
        let shifts = Int(round(dragOffset / cardStride))
        var newIndex = orig + shifts
        newIndex = max(0, min(localBlocks.count - 1, newIndex))
        
        if draggedCurrentIndex != newIndex {
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                draggedCurrentIndex = newIndex
            }
        }
    }
    
    func handleDragEnd() {
        guard let orig = draggedOriginalIndex, let newIdx = draggedCurrentIndex else { return }
        
        withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
            if orig != newIdx {
                let movedItem = localBlocks.remove(at: orig)
                localBlocks.insert(movedItem, at: newIdx)
            }
            draggingID = nil
            dragOffset = 0
            draggedOriginalIndex = nil
            draggedCurrentIndex = nil
        }

        if orig != newIdx {
            for (index, b) in localBlocks.enumerated() {
                b.order = index
            }
        }
    }
    
    func visualOffset(for block: SpendingBlock) -> CGFloat {
        if draggingID == block.id { return dragOffset }
        guard let _ = draggingID,
              let orig = draggedOriginalIndex,
              let curr = draggedCurrentIndex,
              let myIdx = localBlocks.firstIndex(of: block) else { return 0 }
        
        if orig < curr {
            if myIdx > orig && myIdx <= curr { return -cardStride }
        } else if orig > curr {
            if myIdx < orig && myIdx >= curr { return cardStride }
        }
        return 0
    }
}
