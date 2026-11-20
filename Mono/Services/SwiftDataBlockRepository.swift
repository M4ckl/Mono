import Foundation
import SwiftData

/// SwiftData-backed `BlockRepository`. Views never write to the context, only through repositories; every write is
/// saved immediately and rolled back if the save fails.
final class SwiftDataBlockRepository: BlockRepository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    /// Stores the trimmed name; throws `.emptyName` when nothing is left (spec §5.1).
    func create(name: String, currency: Currency) throws -> SpendingBlock {
        guard let name = BlockName.normalized(name) else { throw PersistenceError.emptyName }
        var last = FetchDescriptor<SpendingBlock>(sortBy: [SortDescriptor(\.order, order: .reverse)])
        last.fetchLimit = 1
        let nextOrder = (try context.fetch(last).first?.order ?? -1) + 1
        let block = SpendingBlock(name: name, currency: currency, order: nextOrder)
        context.insert(block)
        try context.saveOrRollback()
        return block
    }

    func rename(_ block: SpendingBlock, to name: String) throws {
        guard let name = BlockName.normalized(name) else { throw PersistenceError.emptyName }
        block.name = name
        try context.saveOrRollback()
    }

    /// Rewrites every past amount at the user's `rate`. Refuses rates outside `ExchangeRate.allowed` and
    /// rates that would round any non-zero amount down to 0.00 or push one above `ExchangeRate.maxConvertedAmount`;
    /// nothing is changed in that case.
    /// Also the way out for a block whose stored currency is unknown, since no default rate is involved.
    func changeCurrency(_ block: SpendingBlock, to currency: Currency, rate: Decimal) throws {
        guard block.currencyCode != currency else { return }
        guard ExchangeRate.allowed.contains(rate) else { throw PersistenceError.rateOutOfRange }

        let converted = block.transactions.map { ($0, ($0.amount * rate).roundedToCents()) }
        guard !converted.contains(where: { $0.0.amount > 0 && $0.1 <= 0 }) else {
            throw PersistenceError.conversionZeroesAmounts
        }
        guard !converted.contains(where: { $0.1.isNaN || $0.1 > ExchangeRate.maxConvertedAmount }) else {
            throw PersistenceError.conversionTooLarge
        }

        for (transaction, amount) in converted {
            transaction.amount = amount
        }
        block.currency = currency.rawValue
        try context.saveOrRollback()
    }

    func reorder(_ blocks: [SpendingBlock]) throws {
        renumber(blocks)
        try context.saveOrRollback()
    }

    /// Deletes and closes the gap, so `order` stays 0…n-1.
    func delete(_ block: SpendingBlock) throws {
        let remaining = try context.fetch(FetchDescriptor<SpendingBlock>(sortBy: SpendingBlock.displayOrder))
            .filter { $0.id != block.id }
        context.delete(block)
        renumber(remaining)
        try context.saveOrRollback()
    }

    func deleteAll() throws {
        for block in try context.fetch(FetchDescriptor<SpendingBlock>()) {
            context.delete(block)
        }
        try context.saveOrRollback()
    }

    func containsBlock(named name: String) throws -> Bool {
        guard let name = BlockName.normalized(name) else { return false }
        return try context.fetch(FetchDescriptor<SpendingBlock>())
            .contains { $0.name.compare(name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }
    }

    private func renumber(_ blocks: [SpendingBlock]) {
        for (index, block) in blocks.enumerated() where block.order != index {
            block.order = index
        }
    }
}
