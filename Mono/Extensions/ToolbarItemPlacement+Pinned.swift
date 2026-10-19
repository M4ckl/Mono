import SwiftUI

extension ToolbarItemPlacement {
    /// Prominent trailing item (Done): pinned above the overflow on iPhone Duo's vertical bars (iOS 27+),
    /// a plain trailing item before that.
    static var pinnedTrailing: ToolbarItemPlacement {
        if #available(iOS 27.0, *) { .topBarPinnedTrailing } else { .topBarTrailing }
    }
}
