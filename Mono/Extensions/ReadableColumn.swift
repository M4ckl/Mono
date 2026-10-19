import SwiftUI

extension View {
    /// Caps the width and centres the content in regular width (inner display, landscape);
    /// compact width keeps the full width. Sizes come from the container, never the screen (spec §8.4.4).
    func readableColumn(maxWidth: CGFloat) -> some View {
        modifier(ReadableColumnModifier(maxWidth: maxWidth))
    }
}

private struct ReadableColumnModifier: ViewModifier {
    let maxWidth: CGFloat
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: horizontalSizeClass == .regular ? maxWidth : .infinity)
            .frame(maxWidth: .infinity)
    }
}
