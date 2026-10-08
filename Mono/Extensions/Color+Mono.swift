import SwiftUI

/// Shared colour tokens that depend on the colour scheme (spec §8.2).
extension Color {
    static func secondaryBlockFill(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? Color(white: 0.1) : Color(white: 0.92)
    }

    static func mutedText(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? Color.white.opacity(0.72) : Color.secondary
    }
}
