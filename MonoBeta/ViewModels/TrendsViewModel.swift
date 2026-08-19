import SwiftUI
import SwiftData

@Observable
final class TrendsViewModel {
    var currentMonth: Date = Date().startOfMonth
    var monthsList: [Date] = []
    var expandedBlockId: UUID? = nil
    
    private let calendar = Calendar.current
    
    func toggleBlock(_ id: UUID) {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            expandedBlockId = (expandedBlockId == id) ? nil : id
        }
    }
    
    func setupMonths() {
        guard monthsList.isEmpty else { return }
        let now = Date()
        guard let start = calendar.date(byAdding: .year, value: -2, to: now),
              let end = calendar.date(byAdding: .month, value: 6, to: now) else { return }
        
        var date = calendar.date(from: calendar.dateComponents([.year, .month], from: start))!
        var res: [Date] = []
        
        while date <= end {
            res.append(date)
            date = calendar.date(byAdding: .month, value: 1, to: date)!
        }
        
        monthsList = res
        
        if let current = calendar.date(from: calendar.dateComponents([.year, .month], from: now)) {
            currentMonth = current
        }
    }
}
