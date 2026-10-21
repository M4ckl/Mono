import SwiftUI

/// Full-width 70pt (Dynamic Type scaled) bottom action (design system style 1): solid white in dark mode, black in light mode, dimmed when disabled.
struct CapsuleButton: View {
    private let title: Text
    private let isEnabled: Bool
    /// Keeps the solid fill at full opacity when disabled (only the label dims), for buttons over scrolling content.
    private let staysSolidWhenDisabled: Bool
    private let action: () -> Void

    init(
        title: LocalizedStringKey,
        isEnabled: Bool = true,
        staysSolidWhenDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = Text(title)
        self.isEnabled = isEnabled
        self.staysSolidWhenDisabled = staysSolidWhenDisabled
        self.action = action
    }

    /// For data that isn't a UI string (e.g. the formatted month).
    init(verbatim title: String, isEnabled: Bool = true, action: @escaping () -> Void) {
        self.title = Text(verbatim: title)
        self.isEnabled = isEnabled
        self.staysSolidWhenDisabled = false
        self.action = action
    }

    @Environment(\.colorScheme) private var colorScheme

    @ScaledMetric private var height: CGFloat = 70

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
        let text = title
            .scaledFont(size: 18, weight: .bold)
            .frame(maxWidth: .infinity)
            .frame(minHeight: min(height, 110))
            .contentShape(Capsule())

        if !isEnabled && staysSolidWhenDisabled {
            let solid: Color = colorScheme == .dark ? .white : .black
            text
                .foregroundStyle((colorScheme == .dark ? Color.black : Color.white).opacity(0.45))
                .background(Capsule().fill(solid))
        } else if !isEnabled && colorScheme == .light {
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
