import SwiftUI

/// Empty state of the recent and full transaction lists.
struct NoTransactionsLabel: View {
    var body: some View {
        Text("No transactions yet")
            .scaledFont(size: 15)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .padding(.top, 16)
    }
}
