import SwiftUI

/// 52pt interactive Liquid Glass circle for horizontal top bars; use it through `TopBarButton`, which swaps in a
/// system button where a custom view isn't presented (iPhone Duo's vertical bars, spec §8.4.3).
struct GlassCircleButton: View {
    let systemName: String
    let label: LocalizedStringKey
    let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    /// Settings → Appearance → Lighter Glass, matching `glassCard()`.
    @Environment(\.usesLighterGlass) private var usesLighterGlass

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .scaledFont(size: 18)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(.primary)
                .frame(width: 52, height: 52)
                .glassEffect(glass, in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var glass: Glass {
        let tint: Color = switch (colorScheme == .dark, usesLighterGlass) {
        case (true, true): Color(white: 0.2).opacity(0.75)
        case (true, false): .black.opacity(0.6)
        default: .white.opacity(0.55)
        }
        return Glass.clear.tint(tint).interactive()
    }
}
