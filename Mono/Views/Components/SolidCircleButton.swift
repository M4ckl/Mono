import SwiftUI

/// Icon-only companion of `CapsuleButton` (design system style 1): a solid circle as tall as the capsule.
struct SolidCircleButton: View {
    let systemName: String
    let label: LocalizedStringKey
    let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric private var size: CGFloat = 70

    var body: some View {
        let side = min(size, 110)
        Button(action: action) {
            Image(systemName: systemName)
                .scaledFont(size: 20, weight: .bold)
                .foregroundStyle(colorScheme == .dark ? Color.black : Color.white)
                .frame(width: side, height: side)
                .background(Circle().fill(colorScheme == .dark ? Color.white : Color.black))
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
