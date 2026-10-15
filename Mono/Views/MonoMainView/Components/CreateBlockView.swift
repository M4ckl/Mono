import SwiftUI

/// The create form as a small sheet; closes only when the block was saved.
struct CreateBlockView: View {
    @Environment(\.dismiss) private var dismiss

    let viewModel: CreateBlockViewModel

    var body: some View {
        CreateBlockForm(viewModel: viewModel, autofocus: true) { dismiss() }
            .padding(.top, 24)
            .monoSheetBackground()
    }
}
