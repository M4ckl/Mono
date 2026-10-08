import Foundation

nonisolated struct DayPoint: Identifiable, Sendable, Hashable {
    let day: Int
    let amount: Double
    let isFuture: Bool

    var id: Int { day }
}
