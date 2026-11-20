import Foundation

/// One backup in iCloud: the CloudKit record name and what Settings shows about it.
nonisolated struct CloudBackupEntry: Equatable, Identifiable, Sendable {
    let id: String
    var info: CloudBackupInfo
}

/// What a record holds now: the encoded archive and the metadata it was saved with.
nonisolated struct CloudBackupContent: Equatable, Sendable {
    var data: Data
    var info: CloudBackupInfo
}

/// Fixed record names, so no query (and no Production index) is needed to find a backup.
nonisolated enum BackupRecordName {
    /// Always the newest backup; older app versions read only this one.
    static let latest = "latest-backup"
    static let slotCount = 5
    static let slots = (0..<slotCount).map(slot)
    static let all = [latest] + slots

    static func slot(_ index: Int) -> String { "backup-slot-\(index)" }
}

/// Pure rules for the history slots (the last `BackupRecordName.slotCount` backups).
nonisolated enum BackupHistory {
    struct SaveTargets: Equatable {
        /// Where the current latest backup is copied first, when no slot holds it yet.
        var preservedLatest: String?
        var newBackup: String
    }

    /// A new backup with the same counts as the newest slot, made within this interval, refreshes that slot.
    static let refreshInterval: TimeInterval = 60 * 60

    /// `count` slots to write: empty ones first, then the oldest; `excluded` ones are never picked.
    static func chooseSlots(_ count: Int, existing: [String: Date], excluding excluded: Set<String> = []) -> [String] {
        let ranked = BackupRecordName.slots.enumerated().filter { !excluded.contains($0.element) }.sorted { a, b in
            switch (existing[a.element], existing[b.element]) {
            case (nil, nil): a.offset < b.offset
            case (nil, _): true
            case (_, nil): false
            case let (x?, y?): x == y ? a.offset < b.offset : x < y
            }
        }
        return ranked.prefix(count).map(\.element)
    }

    /// Where to write `new`. Rules, in order:
    /// - a latest backup no slot holds (older app version) is copied into a slot first;
    /// - a repeat of the newest slot's counts within `refreshInterval` overwrites that slot;
    /// - the slot with the most expenses is never evicted by a backup that looks much smaller than it.
    static func targets(latest: CloudBackupInfo?, slots: [String: CloudBackupInfo], new: CloudBackupInfo) -> SaveTargets {
        let dates = slots.mapValues(\.createdAt)
        let preservesLatest = latest.map { latest in !dates.values.contains(latest.createdAt) } ?? false
        let biggest = slots.max { ($0.value.expenseCount, $0.value.createdAt) < ($1.value.expenseCount, $1.value.createdAt) }
        var excluded: Set<String> = []
        if let biggest, BackupShrinkCheck.isMuchSmaller(new, than: biggest.value) { excluded.insert(biggest.key) }

        if let newest = slots.max(by: { $0.value.createdAt < $1.value.createdAt }),
           newest.value.blockCount == new.blockCount, newest.value.expenseCount == new.expenseCount,
           (0..<refreshInterval).contains(new.createdAt.timeIntervalSince(newest.value.createdAt)) {
            let preserved = preservesLatest ? chooseSlots(1, existing: dates, excluding: excluded.union([newest.key])).first : nil
            return SaveTargets(preservedLatest: preserved, newBackup: newest.key)
        }
        let chosen = chooseSlots(preservesLatest ? 2 : 1, existing: dates, excluding: excluded)
        return SaveTargets(
            preservedLatest: preservesLatest && chosen.count > 1 ? chosen.first : nil,
            newBackup: chosen.last ?? BackupRecordName.slot(0)
        )
    }

    /// Newest first; a slot that holds the same backup as `latest` (same `createdAt`) is listed once.
    static func entries(latest: CloudBackupEntry?, slots: [CloudBackupEntry]) -> [CloudBackupEntry] {
        var seen = Set<Date>()
        let all = (latest.map { [$0] } ?? []) + slots
        return all
            .filter { seen.insert($0.info.createdAt).inserted }
            .sorted { $0.info.createdAt > $1.info.createdAt }
    }
}
