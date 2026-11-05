import SwiftUI

/// A page pushed from Settings: scrolling column on the screen background, tracked title, swipe right to go back,
/// and its own glass Back on a horizontal bar (the system one in a vertical bar or a pane).
struct SettingsSubpage<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content

    @Environment(\.dismiss) private var dismiss
    @Environment(\.presentsInPane) private var presentsInPane
    /// iPhone Duo's vertical bar shows only system buttons.
    @State private var isToolbarVertical = false

    private var usesSystemBar: Bool { isToolbarVertical || presentsInPane }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 20) { content }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .readableColumn(maxWidth: 560)
        }
        .scrollDismissesKeyboard(.interactively)
        .settlesMenus()
        .background(Color.monoBackground.ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .onHorizontalSwipe(right: { dismiss() })
        .navigationBarBackButtonHidden(!usesSystemBar)
        .readsVerticalToolbar($isToolbarVertical)
        .toolbar {
            ToolbarItem(placement: .principal) {
                ScreenTitle(title)
            }
            if !usesSystemBar {
                TopBarButton("Back", systemImage: "chevron.left", placement: .topBarLeading, usesSystemStyle: false) { dismiss() }
            }
        }
    }
}
