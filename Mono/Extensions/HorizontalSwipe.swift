import SwiftUI

extension View {
    /// Calls `onLeft` / `onRight` for a clearly horizontal swipe. Runs alongside child gestures
    /// (scrolling, taps); pass `isEnabled: false` while a child owns horizontal drags.
    func onHorizontalSwipe(isEnabled: Bool = true, left onLeft: (() -> Void)? = nil, right onRight: (() -> Void)? = nil) -> some View {
        simultaneousGesture(
            DragGesture(minimumDistance: 30).onEnded { value in
                let dx = value.translation.width
                guard abs(dx) > 80, abs(dx) > abs(value.translation.height) * 1.5 else { return }
                if dx < 0 {
                    onLeft?()
                } else {
                    onRight?()
                }
            },
            isEnabled: isEnabled
        )
    }
}
