import SwiftUI

extension View {
    /// Clears `focus` on a mostly vertical downward swipe (runs alongside child gestures).
    func dismissKeyboardOnSwipeDown(_ focus: FocusState<Bool>.Binding) -> some View {
        onSwipeDown { focus.wrappedValue = false }
    }

    /// The same for a screen whose fields share one optional focus value.
    func dismissKeyboardOnSwipeDown<Field: Hashable>(_ focus: FocusState<Field?>.Binding) -> some View {
        onSwipeDown { focus.wrappedValue = nil }
    }

    private func onSwipeDown(_ action: @escaping () -> Void) -> some View {
        simultaneousGesture(DragGesture(minimumDistance: 20).onEnded { value in
            if value.translation.height > 40, value.translation.height > abs(value.translation.width) {
                action()
            }
        })
    }
}
