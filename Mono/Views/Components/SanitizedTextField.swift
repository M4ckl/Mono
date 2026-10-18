import SwiftUI

/// A `TextField` for a view-model string that cleans itself in `didSet` (amount, exchange rate, names).
/// A value rewritten inside the binding's own setter never reaches the on-screen field, so the field
/// edits a local copy and writes the cleaned value back on the next update.
struct SanitizedTextField: View {
    let placeholder: LocalizedStringKey
    @Binding var text: String

    @State private var shown = ""

    init(_ placeholder: LocalizedStringKey, text: Binding<String>) {
        self.placeholder = placeholder
        _text = text
    }

    var body: some View {
        TextField(placeholder, text: $shown)
            .onAppear { shown = text }
            .onChange(of: shown) { _, typed in
                text = typed
                if text != typed { shown = text }
            }
            .onChange(of: text) { _, cleaned in
                if shown != cleaned { shown = cleaned }
            }
    }
}
