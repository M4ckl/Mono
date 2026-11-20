import SwiftUI

extension View {
    /// Calls `action` when the calendar day changes (midnight) and when the app becomes active again.
    func onDayChange(perform action: @escaping () -> Void) -> some View {
        modifier(DayChangeModifier(action: action))
    }
}

private struct DayChangeModifier: ViewModifier {
    let action: () -> Void
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .task {
                for await _ in NotificationCenter.default.notifications(named: .NSCalendarDayChanged) {
                    action()
                }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { action() }
            }
    }
}
