import Foundation

/// Persistence for spending blocks. `create` appends after the highest `order`; `delete` cascades.
protocol BlockRepository {
    @discardableResult
    func create(name: String, currency: Currency) throws -> SpendingBlock
    func rename(_ block: SpendingBlock, to name: String) throws
    func changeCurrency(_ block: SpendingBlock, to currency: Currency, rate: Decimal) throws
    func reorder(_ blocks: [SpendingBlock]) throws
    func delete(_ block: SpendingBlock) throws
    func deleteAll() throws
    /// Whether a block already has this name (normalized, case-insensitive).
    func containsBlock(named name: String) throws -> Bool
}
