import Foundation

nonisolated struct SpendingEntry: Sendable, Hashable {
    let amount: Decimal
    let date: Date
    /// Where it was entered; `nil` falls back to the calendar's time zone.
    var timeZone: TimeZone? = nil

    /// The wall-clock day the expense was entered on, so travelling doesn't move it to another day.
    func localDay(in calendar: Calendar) -> DateComponents {
        var calendar = calendar
        if let timeZone { calendar.timeZone = timeZone }
        return calendar.dateComponents([.year, .month, .day], from: date)
    }

    /// Compares the fields `target` sets (year, month and optionally day).
    func isOnDay(_ target: DateComponents, calendar: Calendar) -> Bool {
        let day = localDay(in: calendar)
        return day.year == target.year && day.month == target.month && (target.day == nil || day.day == target.day)
    }
}
