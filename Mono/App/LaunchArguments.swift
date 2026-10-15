import Foundation

/// Process arguments the UI tests pass in.
nonisolated enum LaunchArguments {
    /// Runs on a fresh in-memory store, so UI tests never touch real data.
    private static let uiTesting = "-uiTesting"

    static var isUITesting: Bool {
        ProcessInfo.processInfo.arguments.contains(uiTesting)
    }
}
