import Foundation

extension WidgetSnapshot {
    /// Before the app has written a snapshot: no blocks.
    static func empty(at date: Date) -> WidgetSnapshot {
        WidgetSnapshot(year: 0, month: 0, blockCount: 0, languageCode: nil, small: nil, medium: nil, large: [])
            .current(at: date, calendar: .current)
    }

    static let preview: WidgetSnapshot = {
        let days: [Decimal] = [42, 18, 65, 30, 0, 120, 48, 35, 22, 90, 15, 60, 38, 75, 20, 55, 40, 0, 85, 30, 25, 70, 45, 110, 12, 50, 33, 0, 0, 0]
        let total = Panel(blockName: nil, currency: "USD", total: 1248.5, needs: 820, extra: 168.5, wants: 260, dailyTotals: days)
        let food = Panel(blockName: "Food", currency: "USD", total: 486, needs: 350, extra: 36, wants: 100, dailyTotals: days.reversed())
        return WidgetSnapshot(year: 0, month: 0, blockCount: 3, languageCode: nil, small: total, medium: total, large: [total, food])
    }()
}
