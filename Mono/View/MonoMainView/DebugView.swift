import SwiftUI
import SwiftData

#if DEBUG
struct DebugView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.modelContext) var modelContext
    @Query(sort: \SpendingBlock.name) var blocks: [SpendingBlock]
    
    @State private var selectedBlockID: PersistentIdentifier?
    @State private var amount: String = "500"
    @State private var daysAgo: Double = 0
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Target Block") {
                    Picker("Select Block", selection: $selectedBlockID) {
                        Text("None").tag(nil as PersistentIdentifier?)
                        ForEach(blocks) { block in
                            Text(block.name).tag(block.persistentModelID as PersistentIdentifier?)
                        }
                    }
                }
                
                Section("Transaction Details") {
                    HStack {
                        Text("Amount:")
                        TextField("Sum", text: $amount)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                    }
                    
                    VStack(alignment: .leading) {
                        Text("Days ago: \(Int(daysAgo))")
                        Slider(value: $daysAgo, in: 0...30, step: 1)
                    }
                    
                    Text("Date: \(dateForTransaction.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Button("Inject Transaction") {
                    injectData()
                }
                .disabled(selectedBlockID == nil || amount.isEmpty)
                .frame(maxWidth: .infinity)
                .foregroundColor(.orange)
                
                Section {
                    Button("Quick Add: 5 random transactions") {
                        addRandomData()
                    }
                }
            }
            .navigationTitle("🪲 Debug Injector")
            .toolbar {
                Button("Close") { dismiss() }
            }
        }
    }
    
    private var dateForTransaction: Date {
        Calendar.current.date(byAdding: .day, value: -Int(daysAgo), to: Date()) ?? Date()
    }
    
    private func injectData() {
        guard let blockID = selectedBlockID,
              let block = blocks.first(where: { $0.persistentModelID == blockID }),
              let val = Int(amount) else { return }
        
        let tx = ExpenseTransaction(amount: val, date: dateForTransaction)
        tx.block = block
        dismiss()
    }
    
    private func addRandomData() {
        guard let blockID = selectedBlockID,
              let block = blocks.first(where: { $0.persistentModelID == blockID }) else { return }
        
        for _ in 1...5 {
            let randomAmount = Int.random(in: 100...2000)
            let randomDay = Int.random(in: 0...25)
            let date = Calendar.current.date(byAdding: .day, value: -randomDay, to: Date())!
            
            let tx = ExpenseTransaction(amount: randomAmount, date: date)
            tx.block = block
        }
        dismiss()
    }
}
#endif
