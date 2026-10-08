import SwiftUI

struct CreateBlockForm: View {
    @State private var viewModel = CreateBlockViewModel()
    @FocusState private var isNameFocused: Bool
    
    var autofocus = false
    var onSave: (_ name: String, _ currency: Currency) -> Void

    var body: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 0)

            fieldsRow

            CapsuleButton(title: "CREATE CATEGORY BLOCK", isEnabled: viewModel.isValid, action: save)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 10)
        .contentShape(Rectangle())
        .dismissKeyboardOnSwipeDown($isNameFocused)
        .task {
            guard autofocus else { return }
            // `do`/`catch`: a cancelled sleep must not focus a field that's going away.
            do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
            isNameFocused = true
        }
    }
    
    private var fieldsRow: some View {
        HStack(spacing: 12) {
            nameField
            currencyMenu
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .secondaryBlock()
    }
    
    private var nameField: some View {
        TextField("Name", text: $viewModel.name)
            .focused($isNameFocused)
            .font(.system(size: 20, weight: .medium))
            .submitLabel(.done)
            .onSubmit(save)
    }
    
    private var currencyMenu: some View {
        Menu {
            Picker("Currency", selection: $viewModel.selectedCurrency) {
                ForEach(Currency.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
        } label: {
            HStack(spacing: 4) {
                Text(viewModel.selectedCurrency.rawValue).font(.system(size: 18, weight: .semibold))
                Image(systemName: "chevron.down").font(.system(size: 11, weight: .bold))
            }
            .foregroundStyle(.primary)
        }
        .tint(.primary)
    }
    
    private func save() {
        guard viewModel.isValid else { return }
        isNameFocused = false
        onSave(viewModel.trimmedName, viewModel.selectedCurrency)
    }
}
