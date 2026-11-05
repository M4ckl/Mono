import SwiftUI

/// A `TextField` for a view-model string that cleans itself in `didSet` (amount, exchange rate, names).
/// A value rewritten inside the binding's own setter never reaches the on-screen field, so the field
/// edits a local copy and writes the cleaned value back on the next update.
struct SanitizedTextField: View {
    let placeholder: Text
    @Binding var text: String

    @State private var shown = ""

    init(_ placeholder: LocalizedStringKey, text: Binding<String>) {
        self.placeholder = Text(placeholder)
        _text = text
    }

    /// For a placeholder that is data (e.g. the built-in exchange rate), not a UI string.
    init(verbatimPlaceholder placeholder: String, text: Binding<String>) {
        self.placeholder = Text(verbatim: placeholder)
        _text = text
    }

    var body: some View {
        TextField(text: $shown, prompt: placeholder) { placeholder }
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
