import SwiftUI

extension View {
    /// Covers the screen with the launch look while the app isn't active, so the app-switcher snapshot
    /// shows no amounts or block names. Sheets and covers sit above the root, so each one showing data needs it.
    func privacyCover() -> some View {
        modifier(PrivacyCoverModifier())
    }
}

private struct PrivacyCoverModifier: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .overlay {
                if scenePhase != .active {
                    LaunchView().transition(.opacity)
                }
            }
            // A short fade softens the flash when Control Center or a call makes the app inactive.
            .animation(.easeOut(duration: 0.15), value: scenePhase == .active)
    }
}
