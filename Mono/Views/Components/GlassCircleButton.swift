import SwiftUI

/// 52pt interactive Liquid Glass circle used for every top-bar button. Pair with `.sharedBackgroundVisibility(.hidden)`.
struct GlassCircleButton: View {
    let systemName: String
    let label: LocalizedStringKey
    let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme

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
        (colorScheme == .dark ? Glass.clear.tint(.black.opacity(0.3)) : Glass.clear.tint(.white.opacity(0.55)))
            .interactive()
    }
}
