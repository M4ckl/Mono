import SwiftUI

/// Full-width 70pt bottom action (design system style 1): solid white in dark mode, black in light mode, dimmed when disabled.
struct CapsuleButton: View {
    let title: String
    var isEnabled: Bool = true
    let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    private let height: CGFloat = 70

    var body: some View {
        Button(action: action) {
            label
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .animation(.easeInOut(duration: 0.25), value: isEnabled)
    }
}

extension CapsuleButton {

    @ViewBuilder
    private var label: some View {
        let text = Text(title)
            .font(.system(size: 18, weight: .bold))
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .contentShape(Capsule())

        if !isEnabled && colorScheme == .light {
            text
                .foregroundStyle(Color.primary.opacity(0.7))
                .background {
                    Capsule()
                        .fill(Color.white.opacity(0.55))
                        .overlay {
                            Capsule().strokeBorder(
                                LinearGradient(
                                    colors: [Color.black.opacity(0.12), Color.black.opacity(0.04)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                        }
                }
                .opacity(0.6)
        } else {
            let solid: Color = colorScheme == .dark ? .white : .black
            text
                .foregroundStyle(colorScheme == .dark ? Color.black : Color.white)
                .background(Capsule().fill(solid.opacity(isEnabled ? 1 : 0.25)))
        }
    }
}
