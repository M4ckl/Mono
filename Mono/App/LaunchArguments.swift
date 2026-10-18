import Foundation

nonisolated enum LaunchArguments {
    /// Runs on a fresh in-memory store, so UI tests never touch real data. Debug builds only (UI tests run
    /// Debug), so a release build always opens the real store.
    static var isUITesting: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-uiTesting")
        #else
        false
        #endif
    }
}
