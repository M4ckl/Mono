import SwiftUI

extension View {
    /// Clears `focus` on a mostly vertical downward swipe (runs alongside child gestures).
    func dismissKeyboardOnSwipeDown(_ focus: FocusState<Bool>.Binding) -> some View {
        simultaneousGesture(DragGesture(minimumDistance: 20).onEnded { value in
            if value.translation.height > 40, value.translation.height > abs(value.translation.width) {
                focus.wrappedValue = false
            }
        })
    }
}
