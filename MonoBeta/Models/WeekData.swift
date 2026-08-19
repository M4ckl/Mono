import SwiftUI

struct WeekData: Identifiable {
    let id = UUID()
    let weekNumber: Int
    let amount: Double
    let isFuture: Bool
}
