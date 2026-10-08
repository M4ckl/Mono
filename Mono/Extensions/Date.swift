import Foundation

extension Date {
    func monthYearString() -> String {
        formatted(.dateTime.month(.wide).year())
    }
}
