import Foundation

nonisolated struct SpendingEntry: Sendable, Hashable {
    let amount: Double
    let date: Date
}
