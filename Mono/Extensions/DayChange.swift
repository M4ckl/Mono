import SwiftUI

extension View {
    /// Calls `action` when the calendar day changes: at midnight, and when the app becomes active
    /// again (the system also posts the change on wake-up). Use it to refresh "today" totals.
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
