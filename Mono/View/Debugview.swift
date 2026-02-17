import SwiftUI
import SwiftData

struct DebugView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.modelContext) var modelContext
    @Query var blocks: [SpendingBlock]
    
    @State private var targetDate = Date()
    @State private var selectedBlock: SpendingBlock?
    @State private var amount = "100"
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                
                // ДОБАВЛЕН SCROLLVIEW, ЧТОБЫ ВСЕ ВЛЕЗАЛО
                ScrollView {
                    VStack(spacing: 25) {
                        Text("Time Travel Debugger")
                            .font(.headline).foregroundColor(.gray)
                            .padding(.top)
                        
                        // 1. Выбор Даты
                        VStack(alignment: .leading) {
                            Text("1. Select Date").font(.caption).bold().foregroundColor(.gray)
                            DatePicker("Date", selection: $targetDate, displayedComponents: .date)
                                .datePickerStyle(.graphical)
                                .colorScheme(.dark)
                                .background(Color(white: 0.1))
                                .cornerRadius(20)
                        }
                        
                        // 2. Выбор Блока
                        VStack(alignment: .leading) {
                            Text("2. Select Block").font(.caption).bold().foregroundColor(.gray)
                            if !blocks.isEmpty {
                                HStack {
                                    Text(selectedBlock?.name ?? "Select Block")
                                        .foregroundColor(.white)
                                    Spacer()
                                    Menu {
                                        ForEach(blocks) { block in
                                            Button(block.name) { selectedBlock = block }
                                        }
                                    } label: {
                                        Image(systemName: "chevron.up.chevron.down")
                                            .foregroundColor(.gray)
                                    }
                                }
                                .padding()
                                .background(Color(white: 0.1))
                                .cornerRadius(15)
                            } else {
                                Text("No blocks created yet").foregroundColor(.red)
                            }
                        }
                        
                        // 3. Сумма и добавление
                        VStack(alignment: .leading) {
                            Text("3. Add Transaction").font(.caption).bold().foregroundColor(.gray)
                            HStack {
                                TextField("Amount", text: $amount)
                                    .keyboardType(.numberPad)
                                    .padding()
                                    .background(Color(white: 0.1))
                                    .cornerRadius(15)
                                    .foregroundColor(.white)
                                
                                Button(action: addExpenseAtDate) {
                                    Image(systemName: "plus.circle.fill")
                                        .font(.system(size: 44))
                                        .foregroundColor(selectedBlock == nil ? .gray : .green)
                                }
                                .disabled(selectedBlock == nil)
                            }
                        }
                        
                        Divider().background(Color.white.opacity(0.2))
                        
                        Button("Clear All Data (Danger)") {
                            try? modelContext.delete(model: SpendingBlock.self)
                            try? modelContext.delete(model: ExpenseTransaction.self)
                            let generator = UINotificationFeedbackGenerator()
                            generator.notificationOccurred(.error)
                        }
                        .foregroundColor(.red)
                        .padding(.bottom, 50)
                    }
                    .padding(.horizontal)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }.foregroundColor(.white)
                }
            }
            .onAppear { selectedBlock = blocks.first }
        }
    }
    
    func addExpenseAtDate() {
        guard let block = selectedBlock, let val = Int(amount) else { return }
        let transaction = ExpenseTransaction(amount: val, date: targetDate)
        transaction.block = block
        modelContext.insert(transaction)
        
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
    }
}
