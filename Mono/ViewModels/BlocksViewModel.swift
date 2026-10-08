import Foundation
import Observation
import os

@Observable
final class BlocksViewModel {
    
    private(set) var localBlocks: [SpendingBlock] = []
    var isEditMode = false
    var blockToEdit: SpendingBlock? = nil
    var showCreateBlock = false
    
    private(set) var showDeleteToast = false
    var showDeleteAllAlert = false
    
    private(set) var draggingID: UUID? = nil
    private(set) var draggedOriginalIndex: Int? = nil
    private(set) var draggedCurrentIndex: Int? = nil
    
    private let repository: any BlockRepository
    private var toastTask: Task<Void, Never>?
    
    init(repository: any BlockRepository) {
        self.repository = repository
    }
    
    func syncBlocks(_ newBlocks: [SpendingBlock]) {
        if draggingID == nil && !isEditMode {
            localBlocks = newBlocks
        }
    }

    func endEditMode(with blocks: [SpendingBlock]) {
        isEditMode = false
        syncBlocks(blocks)
    }
    
    func createBlock(name: String, currency: Currency) {
        do {
            try repository.create(name: name, currency: currency)
        } catch {
            Logger.persistence.error("Create block failed: \(error)")
        }
    }
    
    func deleteBlock(_ block: SpendingBlock) {
        do {
            try repository.delete(block)
        } catch {
            Logger.persistence.error("Delete block failed: \(error)")
            return
        }
        localBlocks.removeAll { $0.id == block.id }

        if localBlocks.isEmpty { isEditMode = false }
        
        showDeleteToast = true
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            self?.showDeleteToast = false
        }
    }
    
    func deleteAllBlocks() {
        do {
            try repository.deleteAll()
        } catch {
            Logger.persistence.error("Delete all blocks failed: \(error)")
            return
        }
        localBlocks.removeAll()
        isEditMode = false
    }
    
    func beginDrag(_ block: SpendingBlock) {
        guard draggingID == nil else { return }
        draggingID = block.id
        draggedOriginalIndex = localBlocks.firstIndex(of: block)
        draggedCurrentIndex = draggedOriginalIndex
    }
    
    func updateDrag(toIndex index: Int) {
        guard draggingID != nil, !localBlocks.isEmpty else { return }
        let clamped = max(0, min(localBlocks.count - 1, index))
        if draggedCurrentIndex != clamped {
            draggedCurrentIndex = clamped
        }
    }
    
    func endDrag() {
        defer {
            draggingID = nil
            draggedOriginalIndex = nil
            draggedCurrentIndex = nil
        }
        guard let orig = draggedOriginalIndex, let newIndex = draggedCurrentIndex, orig != newIndex else { return }
        
        let moved = localBlocks.remove(at: orig)
        localBlocks.insert(moved, at: newIndex)
        do {
            try repository.reorder(localBlocks)
        } catch {
            Logger.persistence.error("Reorder failed: \(error)")
        }
    }
    
    /// One-step reorder for accessibility actions, through the same path as a drag.
    func move(_ block: SpendingBlock, by offset: Int) {
        beginDrag(block)
        if let original = draggedOriginalIndex { updateDrag(toIndex: original + offset) }
        endDrag()
    }
    
    func shift(for block: SpendingBlock) -> Int {
        guard draggingID != nil, draggingID != block.id,
              let orig = draggedOriginalIndex,
              let curr = draggedCurrentIndex,
              let myIdx = localBlocks.firstIndex(of: block) else { return 0 }
        
        if orig < curr, myIdx > orig && myIdx <= curr { return -1 }
        if orig > curr, myIdx < orig && myIdx >= curr { return 1 }
        return 0
    }
}
