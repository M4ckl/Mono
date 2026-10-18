import SwiftUI

struct SettingsSectionHeader: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .accessibilityAddTraits(.isHeader)
                .scaledFont(size: 13, weight: .bold)
                .textCase(.uppercase)
                .tracking(1)
            if let detail {
                Text(detail)
                    .scaledFont(size: 13)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
