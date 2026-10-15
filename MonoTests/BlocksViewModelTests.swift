import Testing
import Foundation
import SwiftData
@testable import Mono

@MainActor
struct BlocksViewModelTests {

    private let container: ModelContainer
    private let context: ModelContext
    private let viewModel: BlocksViewModel
    private let blocks: [SpendingBlock]

    init() throws {
        container = try makeContainer()
        context = container.mainContext
        let repository = SwiftDataBlockRepository(context: context)
        blocks = try ["A", "B", "C", "D"].map { try repository.create(name: $0, currency: .pln) }
        viewModel = BlocksViewModel(
            repository: repository,
            expenses: SwiftDataExpenseRepository(context: context, converter: StaticRatesConverter()),
            converter: StaticRatesConverter()
        )
        viewModel.syncBlocks(blocks)
    }

    @Test func dragShiftsTheCardsInBetween() {
        viewModel.enterEditMode()
        viewModel.beginDrag(blocks[0])
        viewModel.updateDrag(toIndex: 2)

        #expect((0..<4).map(viewModel.shift(at:)) == [0, -1, -1, 0])
    }

    @Test func endDragPersistsTheNewOrder() throws {
        viewModel.enterEditMode()
        viewModel.beginDrag(blocks[3])
        viewModel.updateDrag(toIndex: 0)
        viewModel.endDrag()

        #expect(viewModel.localBlocks.map(\.name) == ["D", "A", "B", "C"])
        #expect(try blocksByOrder(context).map(\.name) == ["D", "A", "B", "C"])
        #expect(viewModel.draggingID == nil)
    }

    @Test func updateDragClampsToTheList() {
        viewModel.beginDrag(blocks[1])
        viewModel.updateDrag(toIndex: 99)
        #expect(viewModel.draggedCurrentIndex == 3)
    }

    /// Deleting the last card mid-drag used to leave stale indices that trapped in `endDrag`.
    @Test func deleteDuringDragCancelsItWithoutReordering() throws {
        viewModel.beginDrag(blocks[0])
        viewModel.updateDrag(toIndex: 3)
        viewModel.deleteBlock(blocks[3])

        #expect(viewModel.draggingID == nil)
        viewModel.endDrag()
        #expect(try blocksByOrder(context).map(\.name) == ["A", "B", "C"])
    }

    @Test func cancelledDragLetsSyncResume() {
        viewModel.beginDrag(blocks[0])
        viewModel.cancelDrag()
        viewModel.syncBlocks([blocks[0]])

        #expect(viewModel.localBlocks.count == 1)
        viewModel.beginDrag(blocks[0])
        #expect(viewModel.draggingID == blocks[0].id)
    }

    @Test func endEditModeDropsALiveDrag() {
        viewModel.enterEditMode()
        viewModel.beginDrag(blocks[1])
        viewModel.endEditMode(with: blocks)

        #expect(viewModel.draggingID == nil)
        #expect(viewModel.shift(at: 2) == 0)
    }

    @Test func syncIsIgnoredInEditModeAndResumesAfter() {
        viewModel.enterEditMode()
        viewModel.syncBlocks([blocks[0]])
        #expect(viewModel.localBlocks.count == 4)

        viewModel.endEditMode(with: [blocks[0]])
        #expect(viewModel.localBlocks.count == 1)
    }

    @Test func deleteRemovesTheBlockAndShowsTheToast() throws {
        viewModel.deleteBlock(blocks[1])

        #expect(viewModel.localBlocks.map(\.name) == ["A", "C", "D"])
        #expect(!blocks[1].isAlive)
        #expect(viewModel.showDeleteToast)
        #expect(try context.fetchCount(FetchDescriptor<SpendingBlock>()) == 3)
    }

    @Test func deleteAllLeavesEditMode() throws {
        viewModel.enterEditMode()
        viewModel.deleteAllBlocks()

        #expect(viewModel.localBlocks.isEmpty)
        #expect(!viewModel.isEditMode)
        #expect(try context.fetchCount(FetchDescriptor<SpendingBlock>()) == 0)
    }

    @Test func moveByOneStepReorders() throws {
        viewModel.enterEditMode()
        viewModel.move(blocks[3], by: -2)

        #expect(try blocksByOrder(context).map(\.name) == ["A", "D", "B", "C"])
    }
}
