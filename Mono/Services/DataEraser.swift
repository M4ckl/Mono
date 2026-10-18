import Foundation

/// Settings → Erase All Data: every block and expense (one save, so the widget snapshot is rewritten empty)
/// and the pre-migration backups. Settings stay.
struct DataEraser {
    let blocks: any BlockRepository
    /// `nil` for an in-memory store, which has no backups.
    let storeURL: URL?

    func eraseAll() throws {
        try blocks.deleteAll()
        if let storeURL {
            StoreBackup.removeAll(storeURL: storeURL)
        }
    }
}
