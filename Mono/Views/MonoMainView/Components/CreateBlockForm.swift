import SwiftUI

struct CreateBlockForm: View {
    @State private var viewModel: CreateBlockViewModel
    @FocusState private var isNameFocused: Bool
    
    private let autofocus: Bool
    /// Trends or Blocks opened over the form: its keyboard must close.
    private let isCovered: Bool
    private let onCreated: () -> Void

    init(viewModel: CreateBlockViewModel, autofocus: Bool = false, isCovered: Bool = false, onCreated: @escaping () -> Void = {}) {
        _viewModel = State(initialValue: viewModel)
        self.autofocus = autofocus
        self.isCovered = isCovered
        self.onCreated = onCreated
    }

    var body: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 0)

            fieldsRow

            CapsuleButton(title: "CREATE CATEGORY BLOCK", isEnabled: viewModel.isValid, action: save)
                .accessibilityIdentifier("createBlockButton")
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 10)
        .contentShape(Rectangle())
        .dismissKeyboardOnSwipeDown($isNameFocused)
        .errorAlert($viewModel.errorMessage)
        .alert("Block Already Exists", isPresented: $viewModel.showDuplicateAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Create Anyway") {
                if viewModel.create(allowingDuplicate: true) { onCreated() }
            }
        } message: {
            Text("You already have a block named '\(viewModel.name)'. Do you want to create another one?")
        }
        .onChange(of: isCovered) { _, covered in
            if covered { isNameFocused = false }
        }
        .task {
            guard autofocus else { return }
            do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
            isNameFocused = true
        }
    }
    
    private var fieldsRow: some View {
        HStack(spacing: 12) {
            nameField
            CurrencyPicker(selection: $viewModel.selectedCurrency, size: 18)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 52)
        .secondaryBlock()
    }
    
    private var nameField: some View {
        SanitizedTextField("Name", text: $viewModel.name)
            .focused($isNameFocused)
            .accessibilityIdentifier("blockNameField")
            .scaledFont(size: 20, weight: .medium)
            .submitLabel(.done)
            .onSubmit(save)
    }
    
    private func save() {
        guard viewModel.isValid else { return }
        isNameFocused = false
        if viewModel.create() { onCreated() }
    }
}
