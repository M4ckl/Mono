import SwiftUI

/// Shared colour tokens that depend on the colour scheme (spec §8.2).
extension Color {
    /// `lighter`: the Lighter Glass setting, which lifts dark-mode surfaces so gray blocks stay visible on lighter cards.
    static func secondaryBlockFill(for colorScheme: ColorScheme, lighter: Bool = false) -> Color {
        guard colorScheme == .dark else { return Color(white: 0.92) }
        return lighter ? Color(white: 0.19) : Color(white: 0.1)
    }

    static func mutedText(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? Color.white.opacity(0.72) : Color(white: 0.38)
    }

    /// "Less spent" status colour: darker in light mode for 4.5:1 on the light background; dark mode keeps `.green`.
    static func statusGreen(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? .green : Color(red: 0.10, green: 0.45, blue: 0.19)
    }

    /// "More spent" status colour: darker in light mode for 4.5:1 on the light background; dark mode keeps `.red`.
    static func statusRed(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? .red : Color(red: 0.75, green: 0.15, blue: 0.11)
    }
}

extension EnvironmentValues {
    /// Settings → Appearance → Lighter Glass (dark mode only); set once in `MonoApp`.
    @Entry var usesLighterGlass = false
}
