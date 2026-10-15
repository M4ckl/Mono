import Foundation

/// Today's total against yesterday's, shown on each block card.
nonisolated enum DayComparison: Sendable {
    case less, more, same

    init(today: Decimal, yesterday: Decimal) {
        self = today < yesterday ? .less : today > yesterday ? .more : .same
    }
}
