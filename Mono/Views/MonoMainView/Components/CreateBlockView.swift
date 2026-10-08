import SwiftUI

struct CreateBlockView: View {
    @Environment(\.dismiss) private var dismiss

    var onSave: (_ name: String, _ currency: Currency) -> Void

    var body: some View {
        CreateBlockForm(autofocus: true) { name, currency in
            onSave(name, currency)
            dismiss()
        }
        .padding(.top, 24)
        .monoSheetBackground()
    }
}
