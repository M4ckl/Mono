import SwiftUI

/// The create form as a small sheet; closes only when the block was saved.
struct CreateBlockView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.paneClose) private var paneClose

    /// `@State`: the parent re-renders while the sheet is open and passes a fresh view model each time, which would
    /// reset the typed name. Only the first one is kept.
    @State private var viewModel: CreateBlockViewModel

    init(viewModel: CreateBlockViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        CreateBlockForm(viewModel: viewModel, autofocus: true) { if let paneClose { paneClose() } else { dismiss() } }
            .padding(.top, paneClose == nil ? 24 : 0)
            .monoSheetBackground()
    }
}
