import SwiftUI

/// Backs `monoSheetBackground()`.
private struct SheetBackgroundModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        if colorScheme == .dark {
            content.presentationBackground(Color(white: 0.07))
        } else {
            content
        }
    }
}

extension View {
    /// Background for small bottom sheets: darker in dark mode, system default in light mode.
    func monoSheetBackground() -> some View {
        modifier(SheetBackgroundModifier())
    }
}
