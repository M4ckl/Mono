import SwiftUI

/// The tracked, all-caps top-bar title (BLOCKS, TRENDS): one style so the two panes match.
struct ScreenTitle: View {
    private let title: Text

    init(_ title: LocalizedStringKey) {
        self.title = Text(title)
    }

    /// For data that isn't a UI string (e.g. a block name).
    init(verbatim title: String) {
        self.title = Text(verbatim: title)
    }

    var body: some View {
        title
            .scaledFont(size: 16, weight: .bold)
            .tracking(2)
            .accessibilityAddTraits(.isHeader)
    }
}
