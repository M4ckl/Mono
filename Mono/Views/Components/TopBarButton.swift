import SwiftUI

/// A top-bar button: the 52pt `GlassCircleButton` in a horizontal bar (every iPhone), a system
/// `Button(title, systemImage:)` when `usesSystemStyle` — iPhone Duo's vertical bars and panes, which never
/// present a custom view (spec §8.4.3).
struct TopBarButton: ToolbarContent {
    let placement: ToolbarItemPlacement
    let title: LocalizedStringKey
    let systemImage: String
    let usesSystemStyle: Bool
    let action: () -> Void

    init(
        _ title: LocalizedStringKey,
        systemImage: String,
        placement: ToolbarItemPlacement,
        usesSystemStyle: Bool,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.placement = placement
        self.usesSystemStyle = usesSystemStyle
        self.action = action
    }

    var body: some ToolbarContent {
        if usesSystemStyle {
            ToolbarItem(placement: placement) {
                Button(title, systemImage: systemImage, action: action)
            }
        } else {
            ToolbarItem(placement: placement) {
                GlassCircleButton(systemName: systemImage, label: title, action: action)
            }
            .sharedBackgroundVisibility(.hidden)
        }
    }
}
