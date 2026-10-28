import Foundation

extension Date {
    /// Pass the view's `\.locale`: it carries the app language, `Locale.current` doesn't.
    func monthYearString(locale: Locale = .current) -> String {
        formatted(.dateTime.month(.wide).year().locale(locale))
    }
}
