import SwiftUI

private struct SecondaryBlockModifier: ViewModifier {
    let cornerRadius: CGFloat
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.usesLighterGlass) private var usesLighterGlass

    func body(content: Content) -> some View {
        content.background(
            Color.secondaryBlockFill(for: colorScheme, lighter: usesLighterGlass),
            in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        )
    }
}

extension View {
    /// Solid dark gray / light gray surface for pills, fields and rows (design system style 3).
    func secondaryBlock(cornerRadius: CGFloat = 16) -> some View {
        modifier(SecondaryBlockModifier(cornerRadius: cornerRadius))
    }
}
