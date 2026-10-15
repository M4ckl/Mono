import SwiftUI

/// Full-screen "NO BLOCKS YET" state with a screen-specific hint (Blocks, Trends).
struct EmptyStateLabel: View {
    let subtitle: LocalizedStringKey

    var body: some View {
        VStack(spacing: 8) {
            Text("NO BLOCKS YET")
                .scaledFont(size: 16, weight: .bold)
                .tracking(2)
            Text(subtitle)
                .scaledFont(size: 15)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }
}
