import Foundation

/// Spots a backup that would replace a much bigger one, e.g. from a freshly erased or reinstalled iPhone.
nonisolated enum BackupShrinkCheck {
    /// The iCloud backup is only protected once it holds at least this many expenses / blocks.
    static let minimumProtectedExpenses = 10
    static let minimumProtectedBlocks = 4
    /// "Much smaller" = less than 1 / this of the iCloud backup.
    static let shrinkFactor = 2

    static func isMuchSmaller(_ local: CloudBackupInfo, than latest: CloudBackupInfo) -> Bool {
        let fewerExpenses = latest.expenseCount >= minimumProtectedExpenses
            && local.expenseCount * shrinkFactor < latest.expenseCount
        let fewerBlocks = latest.blockCount >= minimumProtectedBlocks
            && local.blockCount * shrinkFactor < latest.blockCount
        return fewerExpenses || fewerBlocks
    }
}
