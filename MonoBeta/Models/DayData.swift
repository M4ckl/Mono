import SwiftUI

struct DayData: Identifiable {
    let id = UUID()
    let weekdayName: String
    let date: Date
    let amount: Double
    let isFuture: Bool
}
