import SwiftUI
import SwiftData

struct CreateBlockView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) private var colorScheme
    
    @State private var viewModel = CreateBlockViewModel()
    @FocusState private var isNameFocused: Bool
    
    var onSave: (SpendingBlock) -> Void
    
    private var buttonTextColor: Color {
        if !viewModel.isValid { return .gray }
        return colorScheme == .dark ? .black : .white
    }
    
    private var buttonBgColor: Color {
        if !viewModel.isValid { return Color.secondary.opacity(0.2) }
        return colorScheme == .dark ? .white : .black
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(uiColor: .systemBackground).ignoresSafeArea()
                
                VStack(spacing: 25) {
                    TextField("Block Name (e.g. Food)", text: $viewModel.name)
                        .focused($isNameFocused)
                        .font(.system(size: 18, weight: .regular))
                        .padding()
                        .background(colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.05))
                        .cornerRadius(30)
                        .foregroundColor(.primary)
                    
                    Picker("Currency", selection: $viewModel.selectedCurrency) {
                        ForEach(viewModel.currencies, id: \.self) { curr in
                            Text(curr).tag(curr)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)
                    
                    Spacer()
                    
                    Button {
                        if let newBlock = viewModel.createBlock() {
                            onSave(newBlock)
                            dismiss()
                        }
                    } label: {
                        Text("Create")
                            .font(.headline)
                            .foregroundColor(buttonTextColor)
                            .frame(maxWidth: .infinity)
                            .frame(height: 55)
                            .background(buttonBgColor)
                            .cornerRadius(30)
                    }
                    .disabled(!viewModel.isValid)
                    .animation(.easeInOut(duration: 0.2), value: viewModel.isValid)
                }
                .padding(20)
            }
            .navigationTitle("New Block")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }.foregroundColor(.gray)
                }
            }
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    isNameFocused = true
                }
            }
        }
    }
}
