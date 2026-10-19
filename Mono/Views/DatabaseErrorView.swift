import SwiftUI

/// Shown instead of the app when the SwiftData store can't be opened (out of space, a failed migration, …).
/// The pre-migration copy from `StoreBackup` stays in `Application Support/Backups`.
struct DatabaseErrorView: View {
    var body: some View {
        ScrollView {
            content
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        .background(Color.monoBackground.ignoresSafeArea())
    }

    private var content: some View {
        VStack(spacing: 16) {
            Image(systemName: "externaldrive.badge.exclamationmark")
                .scaledFont(size: 48, weight: .medium)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            Text("CAN'T OPEN YOUR DATA")
                .scaledFont(size: 18, weight: .bold)
                .tracking(2)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)

            Text("Your expenses are still on this device and haven't been changed. Close and reopen Mono. If this keeps happening, make sure there is free storage and that Mono is up to date.")
                .scaledFont(size: 15)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 32)
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    DatabaseErrorView()
}
