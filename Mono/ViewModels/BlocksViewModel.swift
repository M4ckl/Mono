import Foundation
import Observation
import os

@Observable
final class BlocksViewModel {
    
    /// Mirror of the `@Query` result for reordering: `syncBlocks` updates it only outside a drag and edit mode;
    /// the new `order` is written back to the models on drag end.
    private(set) var localBlocks: [SpendingBlock] = []
    private(set) var isEditMode = false
    /// Settable for the cover / sheet / alert bindings (system dismiss); open them with the intents below.
    var editor: EditBlockViewModel?
    var showCreateBlock = false
    var showDeleteAllAlert = false
    
    private(set) var showDeleteToast = false
    /// Bumped after a block edit is saved, for the success haptic (the edit screen is gone by then).
    private(set) var savedCount = 0
    var errorMessage: String?
    
    private(set) var draggingID: UUID? = nil
    private(set) var draggedOriginalIndex: Int? = nil
    private(set) var draggedCurrentIndex: Int? = nil
    
    private let repository: any BlockRepository
    private let expenses: any ExpenseRepository
    private let converter: any CurrencyConverter
    private let defaultCurrency: () -> Currency
    private var toastTask: Task<Void, Never>?
    
    init(
        repository: any BlockRepository,
        expenses: any ExpenseRepository,
        converter: any CurrencyConverter,
        defaultCurrency: @escaping () -> Currency = { .pln }
    ) {
        self.repository = repository
        self.expenses = expenses
        self.converter = converter
        self.defaultCurrency = defaultCurrency
    }
    
    isolated deinit {
        toastTask?.cancel()
    }
    
    func enterEditMode() {
        isEditMode = true
    }
    
    /// Built once per open: the cover's content closure re-runs on every `BlocksView` render.
    func edit(_ block: SpendingBlock) {
        editor = EditBlockViewModel(block: block, repository: repository, expenses: expenses, converter: converter)
    }
    
    func startCreatingBlock() {
        showCreateBlock = true
    }
    
    func requestDeleteAll() {
        showDeleteAllAlert = true
    }
    
    func blockSaved() {
        savedCount += 1
    }
    
    func makeCreateBlockViewModel() -> CreateBlockViewModel {
        CreateBlockViewModel(repository: repository, defaultCurrency: defaultCurrency)
    }
    
    func syncBlocks(_ newBlocks: [SpendingBlock]) {
        if draggingID == nil && !isEditMode {
            localBlocks = newBlocks
        }
    }

    func endEditMode(with blocks: [SpendingBlock]) {
        cancelDrag()
        isEditMode = false
        syncBlocks(blocks)
    }
    
    func deleteBlock(_ block: SpendingBlock) {
        guard block.isAlive else { return }
        do {
            try repository.delete(block)
        } catch {
            Logger.persistence.error("Delete block failed: \(error)")
            errorMessage = error.userMessage
            return
        }
        cancelDrag()
        // By identity: a deleted model's properties (even `id`) must not be read.
        localBlocks.removeAll { $0 === block }

        if localBlocks.isEmpty { isEditMode = false }
        
        showDeleteToast = true
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            guard !Task.isCancelled else { return }
            self?.showDeleteToast = false
        }
    }
    
    func deleteAllBlocks() {
        do {
            try repository.deleteAll()
        } catch {
            Logger.persistence.error("Delete all blocks failed: \(error)")
            errorMessage = error.userMessage
            return
        }
        cancelDrag()
        localBlocks.removeAll()
        isEditMode = false
    }
    
    func beginDrag(_ block: SpendingBlock) {
        guard draggingID == nil, block.isAlive, let index = localBlocks.firstIndex(of: block) else { return }
        draggingID = block.id
        draggedOriginalIndex = index
        draggedCurrentIndex = index
    }
    
    /// Drops a drag without reordering: the gesture was cancelled (no `onEnded`) or the list changed under it.
    func cancelDrag() {
        draggingID = nil
        draggedOriginalIndex = nil
        draggedCurrentIndex = nil
    }
    
    func updateDrag(toIndex index: Int) {
        guard draggingID != nil, !localBlocks.isEmpty else { return }
        let clamped = max(0, min(localBlocks.count - 1, index))
        if draggedCurrentIndex != clamped {
            draggedCurrentIndex = clamped
        }
    }
    
    func endDrag() {
        defer { cancelDrag() }
        guard let orig = draggedOriginalIndex, let newIndex = draggedCurrentIndex, orig != newIndex,
              localBlocks.indices.contains(orig), localBlocks.indices.contains(newIndex) else { return }
        
        let previous = localBlocks
        let moved = localBlocks.remove(at: orig)
        localBlocks.insert(moved, at: newIndex)
        do {
            try repository.reorder(localBlocks)
        } catch {
            Logger.persistence.error("Reorder failed: \(error)")
            localBlocks = previous
            errorMessage = error.userMessage
        }
    }
    
    /// One-step reorder for accessibility actions, through the same path as a drag. Ignored mid-drag.
    func move(_ block: SpendingBlock, by offset: Int) {
        guard draggingID == nil else { return }
        beginDrag(block)
        if let original = draggedOriginalIndex { updateDrag(toIndex: original + offset) }
        endDrag()
    }
    
    /// How many slots (−1/0/+1) the card at `index` in `localBlocks` moves aside for the dragged one.
    func shift(at index: Int) -> Int {
        guard draggingID != nil,
              let orig = draggedOriginalIndex,
              let curr = draggedCurrentIndex,
              index != orig else { return 0 }
        
        if orig < curr, index > orig && index <= curr { return -1 }
        if orig > curr, index < orig && index >= curr { return 1 }
        return 0
    }
}
