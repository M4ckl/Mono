import SwiftUI

/// The create form as a small sheet; closes only when the block was saved.
struct CreateBlockView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.paneClose) private var paneClose

    let viewModel: CreateBlockViewModel

    var body: some View {
        CreateBlockForm(viewModel: viewModel, autofocus: true) { if let paneClose { paneClose() } else { dismiss() } }
            .padding(.top, paneClose == nil ? 24 : 0)
            .monoSheetBackground()
    }
}
