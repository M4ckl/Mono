import Foundation

/// How a transaction list is ordered. `title` is the label shown in the segmented picker.
nonisolated enum TransactionSortOrder: CaseIterable, Identifiable, Sendable {
    case date
    case amount

    var id: Self { self }

    var title: String {
        switch self {
        case .date: "Date"
        case .amount: "Amount"
        }
    }
}

/// Shared ordering for the recent list (Edit block) and the full history.
enum TransactionSorting {
    /// Date: newest first. Amount: largest first, ties newest first.
    static func sorted(_ transactions: [ExpenseTransaction], by order: TransactionSortOrder) -> [ExpenseTransaction] {
        switch order {
        case .date:
            transactions.sorted { $0.date > $1.date }
        case .amount:
            transactions.sorted { $0.amount != $1.amount ? $0.amount > $1.amount : $0.date > $1.date }
        }
    }
}
