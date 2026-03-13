import SwiftData
import SwiftUI

struct AddExpenseView: View {
    @Environment(\.dismiss) var dismiss
    @Query(sort: \SpendingBlock.name) var blocks: [SpendingBlock]
    
    @AppStorage("appTheme") private var currentTheme: AppTheme = .mono
    @Environment(\.colorScheme) private var colorScheme
    
    @FocusState private var isInputFocused: Bool
    @State private var amountString = ""
    @State private var selectedBlock: SpendingBlock?

    private var canSave: Bool {
        !amountString.isEmpty && selectedBlock != nil && (Int(amountString) ?? 0) > 0
    }

    private var buttonTextColor: Color {
        if !canSave { return .gray }
        return currentTheme == .mono ? (colorScheme == .dark ? .black : .white) : .white
    }
    
    private var buttonBgColor: Color {
        if !canSave { return Color.secondary.opacity(0.2) }
        return currentTheme == .mono ? (colorScheme == .dark ? .white : .black) : currentTheme.accentColor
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
            .onAppear(perform: setupInitialState)
        }
    }
}

// MARK: - UI Components
extension AddExpenseView {
    
    private var amountInputSection: some View {
        VStack(spacing: 10) {
            Text("AMOUNT")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.gray)
                .tracking(2)
            
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                TextField("0", text: $amountString)
                    .keyboardType(.numberPad)
                    .focused($isInputFocused)
                    .font(.system(size: 70, weight: .bold, design: .rounded))
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.center)
                    .frame(width: 200)
                    // Уменьшаем шрифт, если ввели миллиард, чтобы не обрезалось
                    .minimumScaleFactor(0.5)
                    .onChange(of: amountString) { _, newValue in
                        amountString = newValue.filter { "0123456789".contains($0) }
                    }
                
                Text(selectedBlock?.currency ?? "$")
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
                            isSelected: selectedBlock == block
                        )
                        .onTapGesture {
                            withAnimation(.spring()) {
                                selectedBlock = block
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
        .disabled(!canSave)
        .padding(.bottom, 20)
        .animation(.easeInOut(duration: 0.2), value: canSave)
    }
}

// MARK: - Logic
extension AddExpenseView {
    
    private func setupInitialState() {
        if selectedBlock == nil {
            selectedBlock = blocks.first
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            isInputFocused = true
        }
    }
    
    private func saveExpense() {
        guard let block = selectedBlock,
              let amount = Int(amountString),
              amount > 0 else { return }
        
        let transaction = ExpenseTransaction(amount: amount, date: Date())
        transaction.block = block
        
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
        
        dismiss()
    }
}

struct BlockSelectionChip: View {
    @AppStorage("appTheme") private var currentTheme: AppTheme = .mono
    @Environment(\.colorScheme) private var colorScheme
    let block: SpendingBlock
    let isSelected: Bool
    
    var body: some View {
        HStack {
            Circle()
                .fill(isSelected ? (colorScheme == .dark ? .black : .white) : .gray)
                .frame(width: 8, height: 8)
            
            Text(block.name)
                .font(.system(size: 14, weight: .medium))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(isSelected ? currentTheme.accentColor : (colorScheme == .dark ? Color(white: 0.15) : Color.black.opacity(0.05)))
        .foregroundColor(isSelected ? (colorScheme == .dark ? .black : .white) : .primary)
        .cornerRadius(20)
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(colorScheme == .dark ? Color.white.opacity(0.1) : Color.clear, lineWidth: 1)
        )
    }
}
