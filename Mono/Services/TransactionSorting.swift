import Foundation

/// How a transaction list is ordered. `title` is the label shown in the segmented picker.
nonisolated enum TransactionSortOrder: CaseIterable, Identifiable, Sendable {
    case date
    case amount

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .date: "Date"
        case .amount: "Amount"
        }
    }
}

/// Shared ordering for the recent list (Edit block) and the full history.
enum TransactionSorting {
    /// Date: newest first, ties largest first. Amount: largest first, ties newest first.
    /// The id is the last tie-breaker, so equal rows never swap between renders.
    static func sorted(_ transactions: [ExpenseTransaction], by order: TransactionSortOrder) -> [ExpenseTransaction] {
        transactions.sorted { lhs, rhs in
            switch order {
            case .date:
                if lhs.date != rhs.date { return lhs.date > rhs.date }
                if lhs.amount != rhs.amount { return lhs.amount > rhs.amount }
            case .amount:
                if lhs.amount != rhs.amount { return lhs.amount > rhs.amount }
                if lhs.date != rhs.date { return lhs.date > rhs.date }
            }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }
}
