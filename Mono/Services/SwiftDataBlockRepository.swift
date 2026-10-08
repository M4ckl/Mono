import Foundation
import SwiftData

/// SwiftData-backed `BlockRepository`. Multi-object changes (currency, reorder, delete all) save explicitly.
final class SwiftDataBlockRepository: BlockRepository {
    private let context: ModelContext
    
    init(context: ModelContext) {
        self.context = context
    }
    
    func create(name: String, currency: Currency) throws -> SpendingBlock {
        var last = FetchDescriptor<SpendingBlock>(sortBy: [SortDescriptor(\.order, order: .reverse)])
        last.fetchLimit = 1
        let nextOrder = (try context.fetch(last).first?.order ?? -1) + 1
        let block = SpendingBlock(name: name, currency: currency, order: nextOrder)
        context.insert(block)
        return block
    }
    
    func rename(_ block: SpendingBlock, to name: String) throws {
        block.name = name
    }
    
    func changeCurrency(_ block: SpendingBlock, to currency: Currency, rate: Decimal) throws {
        guard block.currencyCode != currency, rate > 0 else { return }
        let factor = NSDecimalNumber(decimal: rate).doubleValue
        for transaction in block.transactions {
            transaction.amount = (transaction.amount * factor).roundedToCents()
        }
        block.currencyCode = currency
        try context.save()
    }
    
    func reorder(_ blocks: [SpendingBlock]) throws {
        for (index, block) in blocks.enumerated() where block.order != index {
            block.order = index
        }
        try context.save()
    }
    
    func delete(_ block: SpendingBlock) throws {
        context.delete(block)
    }
    
    func deleteAll() throws {
        for block in try context.fetch(FetchDescriptor<SpendingBlock>()) {
            context.delete(block)
        }
        try context.save()
    }
}
