import Foundation

extension Calendar {
    /// Months and the 2100 limit are Gregorian; other calendars (e.g. Buddhist, where 2100 is 1557 CE)
    /// would put the upper bound before the lower one and trap. Keeps the user's zone and week rules.
    nonisolated var gregorianMatching: Calendar {
        guard identifier != .gregorian else { return self }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        calendar.locale = locale
        calendar.firstWeekday = firstWeekday
        calendar.minimumDaysInFirstWeek = minimumDaysInFirstWeek
        return calendar
    }
}
