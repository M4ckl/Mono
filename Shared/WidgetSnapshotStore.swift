import Foundation
import os

nonisolated enum WidgetSnapshotStore {
    static let appGroup = "group.mikhailromaniuk.Mono"
    private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Mono", category: "widget")

    /// `nil` when the App Group isn't available (missing entitlement).
    static var defaultURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
            .appending(path: "widget-snapshot.json")
    }

    /// `nil` before the app has written one; an unreadable file is logged and also gives `nil`.
    static func load(from url: URL? = defaultURL) -> WidgetSnapshot? {
        guard let url else { return nil }
        do {
            return try JSONDecoder().decode(WidgetSnapshot.self, from: Data(contentsOf: url))
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        } catch {
            logger.error("Widget snapshot unreadable: \(error)")
            return nil
        }
    }

    static func save(_ snapshot: WidgetSnapshot, to url: URL) throws {
        // Readable while the device is locked after the first unlock, when the widget refreshes at midnight.
        try JSONEncoder().encode(snapshot).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}
