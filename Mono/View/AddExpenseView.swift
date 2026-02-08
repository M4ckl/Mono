import SwiftData
import SwiftUI

struct AddExpenseView: View {
    @Environment(\.dismiss) var dismiss
    @Query(sort: \SpendingBlock.name) var blocks: [SpendingBlock] // Получаем блоки из базы
    
    @State private var amountString = ""
    @State private var selectedBlock: SpendingBlock?
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(white: 0.05).ignoresSafeArea()
                
                VStack(spacing: 30) {
                    // 1. Ввод суммы (Огромные цифры)
                    VStack(spacing: 10) {
                        Text("AMOUNT")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.gray)
                            .tracking(2)
                        
                        HStack(alignment: .firstTextBaseline, spacing: 5) {
                            TextField("0", text: $amountString)
                                .keyboardType(.numberPad) // Только цифры
                                .font(.system(size: 70, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                                .multilineTextAlignment(.center)
                                .frame(width: 200) // Ограничиваем ширину
                                .onChange(of: amountString) { _, newValue in
                                    // Фильтр: оставляем только цифры
                                    amountString = newValue.filter { "0123456789".contains($0) }
                                }
                            
                            // Валюта выбранного блока
                            Text(selectedBlock?.currency ?? "$")
                                .font(.system(size: 30, weight: .medium))
                                .foregroundColor(.gray)
                        }
                    }
                    .padding(.top, 40)
                    
                    Divider().background(Color.white.opacity(0.1))
                    
                    // 2. Выбор блока (Горизонтальный список)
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
                    
                    Spacer()
                    
                    // 3. Кнопка "Add Expense"
                    Button {
                        if let block = selectedBlock, let amount = Int(amountString), amount > 0 {
                            // OLD WAY: block.amount += amount
                            
                            // NEW WAY: Create a transaction
                            let transaction = ExpenseTransaction(amount: amount, date: Date())
                            transaction.block = block // Link to block
                            
                            // SwiftData automatically handles the relationship save
                            // context.insert is implied via the relationship
                            
                            let generator = UINotificationFeedbackGenerator()
                            generator.notificationOccurred(.success)
                            dismiss()
                        }
                    } label: {
                        Text("Add Expense")
                            .font(.headline)
                            .foregroundColor(canSave ? .black : .white.opacity(0.3))
                            .frame(maxWidth: .infinity)
                            .frame(height: 55)
                            .background(canSave ? Color.white : Color(white: 0.15))
                            .cornerRadius(30)
                    }
                    .disabled(!canSave)
                    .padding(.bottom, 20)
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
            // Автоматически выбираем первый блок при открытии
            .onAppear {
                if selectedBlock == nil {
                    selectedBlock = blocks.first
                }
            }
        }
    }
    
    // Проверка, можно ли сохранить
    var canSave: Bool {
        return !amountString.isEmpty && selectedBlock != nil && (Int(amountString) ?? 0) > 0
    }
}

// Маленький компонент для выбора блока (Чипс)
struct BlockSelectionChip: View {
    let block: SpendingBlock
    let isSelected: Bool
    
    var body: some View {
        HStack {
            // Кружочек статуса
            Circle()
                .fill(isSelected ? .black : .gray)
                .frame(width: 8, height: 8)
            
            Text(block.name)
                .font(.system(size: 14, weight: .medium))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(isSelected ? Color.white : Color(white: 0.12))
        .foregroundColor(isSelected ? .black : .white)
        .cornerRadius(20)
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(Color.white.opacity(0.1), lineWidth: 1)
        )
    }
}
