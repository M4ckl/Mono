import SwiftUI
import SwiftData

struct DebugView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.modelContext) var modelContext
    @Query var blocks: [SpendingBlock]
    @Query var transactions: [ExpenseTransaction]
    
    // Состояния для "Путешествия во времени"
    @State private var targetDate = Date()
    @State private var selectedBlock: SpendingBlock?
    @State private var customAmount = "50"
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 30) {
                        
                        // MARK: - SECTION 1: MAGIC FILL
                        // Генерация данных для проверки графика
                        VStack(alignment: .leading, spacing: 15) {
                            Text("TEST DATA GENERATOR")
                                .font(.caption).bold().foregroundColor(.gray)
                            
                            Button(action: generateRandomHistory) {
                                HStack {
                                    Image(systemName: "wand.and.stars")
                                    Text("Generate 7 Days History")
                                }
                                .font(.headline)
                                .foregroundColor(.black)
                                .frame(maxWidth: .infinity)
                                .frame(height: 55)
                                .background(Color.white)
                                .cornerRadius(20)
                            }
                            
                            Text("Adds random transactions to existing blocks for the past week to enable Trends formulas.")
                                .font(.caption2)
                                .foregroundColor(.gray)
                        }
                        .padding()
                        .background(Color(white: 0.1))
                        .cornerRadius(20)
                        
                        // MARK: - SECTION 2: TIME TRAVEL
                        // Добавление траты задним числом
                        VStack(alignment: .leading, spacing: 15) {
                            Text("TIME TRAVEL INPUT")
                                .font(.caption).bold().foregroundColor(.gray)
                            
                            DatePicker("Target Date", selection: $targetDate, displayedComponents: .date)
                                .datePickerStyle(.compact)
                                .colorScheme(.dark)
                            
                            if !blocks.isEmpty {
                                Picker("Block", selection: $selectedBlock) {
                                    Text("Select Block").tag(nil as SpendingBlock?)
                                    ForEach(blocks) { block in
                                        Text(block.name).tag(block as SpendingBlock?)
                                    }
                                }
                                .pickerStyle(.menu)
                                .accentColor(.white)
                                .padding(10)
                                .background(Color.white.opacity(0.1))
                                .cornerRadius(10)
                            }
                            
                            HStack {
                                TextField("Amount", text: $customAmount)
                                    .keyboardType(.numberPad)
                                    .padding()
                                    .background(Color.white.opacity(0.1))
                                    .cornerRadius(10)
                                    .foregroundColor(.white)
                                
                                Button(action: addBackdatedExpense) {
                                    Image(systemName: "plus.circle.fill")
                                        .font(.system(size: 40))
                                        .foregroundColor(.green)
                                }
                                .disabled(selectedBlock == nil)
                            }
                        }
                        .padding()
                        .background(Color(white: 0.1))
                        .cornerRadius(20)
                        
                        // MARK: - SECTION 3: DANGER ZONE
                        VStack(alignment: .leading, spacing: 15) {
                            Text("DANGER ZONE")
                                .font(.caption).bold().foregroundColor(.red)
                            
                            Button(action: clearAllHistory) {
                                HStack {
                                    Image(systemName: "trash.fill")
                                    Text("Clear History Only")
                                }
                                .foregroundColor(.red)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color.red.opacity(0.15))
                                .cornerRadius(15)
                            }
                            
                            Button(action: nukeEverything) {
                                HStack {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                    Text("Delete All Blocks & Data")
                                }
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color.red)
                                .cornerRadius(15)
                            }
                        }
                        .padding()
                        .background(Color(white: 0.1))
                        .cornerRadius(20)
                        
                        // Stats
                        Text("Total Transactions: \(transactions.count)")
                            .font(.caption)
                            .foregroundColor(.gray)
                    }
                    .padding()
                }
            }
            .navigationTitle("Debugger")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }.foregroundColor(.white)
                }
            }
            .onAppear {
                if selectedBlock == nil {
                    selectedBlock = blocks.first
                }
            }
        }
    }
    
    // MARK: - LOGIC
    
    func generateRandomHistory() {
        guard !blocks.isEmpty else { return }
        
        let calendar = Calendar.current
        // Генерируем данные за последние 10 дней
        for dayOffset in 0..<10 {
            guard let date = calendar.date(byAdding: .day, value: -dayOffset, to: Date()) else { continue }
            
            // 1-3 транзакции в день
            let transactionsCount = Int.random(in: 1...3)
            
            for _ in 0..<transactionsCount {
                let randomBlock = blocks.randomElement()!
                let randomAmount = Int.random(in: 10...150)
                
                let transaction = ExpenseTransaction(amount: randomAmount, date: date)
                transaction.block = randomBlock
                modelContext.insert(transaction)
            }
        }
        
        // Вибрация
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
    
    func addBackdatedExpense() {
        guard let block = selectedBlock, let amount = Int(customAmount) else { return }
        
        let transaction = ExpenseTransaction(amount: amount, date: targetDate)
        transaction.block = block
        modelContext.insert(transaction)
        
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
    
    func clearAllHistory() {
        // Удаляем только транзакции, блоки оставляем
        for transaction in transactions {
            modelContext.delete(transaction)
        }
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
    
    func nukeEverything() {
        try? modelContext.delete(model: SpendingBlock.self)
        try? modelContext.delete(model: ExpenseTransaction.self)
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
    }
}
