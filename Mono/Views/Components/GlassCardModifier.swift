import SwiftUI

enum GlassCardTiming {
    static let fade: Double = 0.25
}

private struct GlassCardModifier: ViewModifier {
    let cornerRadius: CGFloat
    let isStatic: Bool
    @Environment(\.colorScheme) private var colorScheme
    /// Dark mode only: a lighter tint that keeps the same glass, border and shape.
    @Environment(\.usesLighterGlass) private var usesLighterGlass

    private var isLighterDark: Bool { colorScheme == .dark && usesLighterGlass }

    private var glassFill: Color {
        if isLighterDark { return Color.white.opacity(0.07) }
        return colorScheme == .dark ? Color.white.opacity(0.02) : Color.white.opacity(0.55)
    }

    private var staticFill: Color {
        if isLighterDark { return Color(white: 0.13) }
        return colorScheme == .dark ? Color(white: 0.06) : Color.white.opacity(0.92)
    }

    private var glass: Glass {
        if isLighterDark { return .clear.tint(Color(white: 0.13).opacity(0.85)) }
        return colorScheme == .dark ? .clear.tint(.black.opacity(0.9)) : .clear
    }

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        content
            .background { surface(in: shape) }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            (colorScheme == .dark ? Color.white : Color.black).opacity(colorScheme == .dark ? 0.35 : 0.12),
                            (colorScheme == .dark ? Color.white : Color.black).opacity(0.04)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
            }
            .shadow(color: colorScheme == .light ? .black.opacity(0.05) : .clear, radius: 10, y: 5)
    }

    private func surface(in shape: RoundedRectangle) -> some View {
        ZStack {
            if isStatic {
                shape.fill(staticFill)
                    .transition(.opacity)
            } else {
                shape.fill(glassFill)
                    .glassEffect(glass, in: shape)
                    .glassEffectTransition(.identity)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: GlassCardTiming.fade).delay(isStatic ? 0 : GlassCardTiming.fade), value: isStatic)
        .animation(.smooth(duration: 0.4), value: usesLighterGlass)
    }
}

extension View {
    /// Primary Liquid Glass card surface with a gradient hairline border. Pass `isStatic: true`
    /// while the card rotates or scales: glass doesn't follow transforms, so it cross-fades to a solid look-alike.
    func glassCard(cornerRadius: CGFloat = 30, isStatic: Bool = false) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius, isStatic: isStatic))
    }
}
