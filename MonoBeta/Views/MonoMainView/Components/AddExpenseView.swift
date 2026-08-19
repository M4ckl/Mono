import SwiftData
import SwiftUI

struct AddExpenseView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Query(sort: \SpendingBlock.name) var blocks: [SpendingBlock]
    
    @State private var viewModel = AddExpenseViewModel()
    @FocusState private var isInputFocused: Bool
    
    private var buttonTextColor: Color {
        if !viewModel.canSave { return .gray }
        return colorScheme == .dark ? .black : .white
    }
    
    private var buttonBgColor: Color {
        if !viewModel.canSave { return Color.secondary.opacity(0.2) }
        return colorScheme == .dark ? .white : .black
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(uiColor: .systemBackground).ignoresSafeArea()
                
                VStack(spacing: 30) {
                    amountInputSection
                    
                    Divider()
                        .background(Color.secondary.opacity(0.2))
                    
                    blockSelectionSection
                    
                    Spacer()
                    
                    saveButton
                }
                .padding(20)
            }
            .navigationTitle("New Expense")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }.foregroundColor(.gray)
                }
            }
            .onAppear {
                viewModel.setupInitialState(with: blocks)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    isInputFocused = true
                }
            }
        }
    }
}

extension AddExpenseView {
    
    private var amountInputSection: some View {
        VStack(spacing: 10) {
            Text("AMOUNT")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.gray)
                .tracking(2)
            
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                TextField("0", text: $viewModel.amountString)
                    .keyboardType(.decimalPad)
                    .focused($isInputFocused)
                    .font(.system(size: 70, weight: .bold, design: .rounded))
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.center)
                    .frame(width: 200)
                    .minimumScaleFactor(0.5)
                    .onChange(of: viewModel.amountString) { _, newValue in
                        viewModel.amountString = newValue.filter { "0123456789.,".contains($0) }
                    }
                
                Text(viewModel.selectedBlock?.currency ?? "$")
                    .font(.system(size: 30, weight: .medium))
                    .foregroundColor(.gray)
            }
        }
        .padding(.top, 40)
    }
    
    private var blockSelectionSection: some View {
        VStack(alignment: .leading, spacing: 15) {
            Text("SELECT BLOCK")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.gray)
                .tracking(2)
                .padding(.horizontal)
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(blocks) { block in
                        BlockSelectionChip(
                            block: block,
                            isSelected: viewModel.selectedBlock == block
                        )
                        .onTapGesture {
                            withAnimation(.spring()) {
                                viewModel.selectedBlock = block
                            }
                        }
                    }
                }
                .padding(.horizontal)
            }
        }
    }
    
    private var saveButton: some View {
        Button(action: saveExpense) {
            Text("Add Expense")
                .font(.headline)
                .foregroundColor(buttonTextColor)
                .frame(maxWidth: .infinity)
                .frame(height: 55)
                .background(buttonBgColor)
                .cornerRadius(30)
        }
        .disabled(!viewModel.canSave)
        .padding(.bottom, 20)
        .animation(.easeInOut(duration: 0.2), value: viewModel.canSave)
    }
    
    private func saveExpense() {
        if let _ = viewModel.createTransaction() {
            
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)
            
            dismiss()
        }
    }
}
