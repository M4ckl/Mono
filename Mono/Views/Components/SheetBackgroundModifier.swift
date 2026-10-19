import SwiftUI

private struct SheetBackgroundModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        if colorScheme == .dark {
            content.presentationBackground(Color.monoDarkSheetFill)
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

extension Color {
    /// Dark-mode fill of small sheets (also the in-pane sheet panel).
    static let monoDarkSheetFill = Color(white: 0.07)
}
