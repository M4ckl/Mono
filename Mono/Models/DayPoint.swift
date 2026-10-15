import Foundation

nonisolated struct DayPoint: Identifiable, Sendable, Hashable {
    let day: Int
    /// Start of that day, for labels.
    let date: Date
    let amount: Decimal
    let isFuture: Bool

    var id: Int { day }
    /// For drawing only; money stays `Decimal`.
    var plotValue: Double { amount.doubleValue }
}
