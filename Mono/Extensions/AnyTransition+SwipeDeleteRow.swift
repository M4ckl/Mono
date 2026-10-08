import SwiftUI

/// Removal transition for `SwipeToDeleteRow`: fades and shrinks slightly as the row collapses.
extension AnyTransition {
    static var swipeDeleteRow: AnyTransition {
        .asymmetric(
            insertion: .opacity,
            removal: .opacity.combined(with: .scale(scale: 0.92, anchor: .center))
        )
    }
}
