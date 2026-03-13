import SwiftUI
import SwiftData

enum Currency: String, CaseIterable {
    case usd = "USD"
    case eur = "EUR"
    case pln = "PLN"

    func defaultRate(to target: Currency) -> Double {
        let pair = "\(self.rawValue)-\(target.rawValue)"
        switch pair {
        case "USD-EUR": return 0.92
        case "EUR-USD": return 1.08
        case "USD-PLN": return 4.00
        case "PLN-USD": return 0.25
        case "EUR-PLN": return 4.30
        case "PLN-EUR": return 0.23
        default: return 1.0
        }
    }
}

struct EditBlockView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("appTheme") private var currentTheme: AppTheme = .mono
    
    let block: SpendingBlock
    
    @State private var newName: String
    @State private var newCurrency: Currency
    @State private var exchangeRateString: String = "1.0"
    
    init(block: SpendingBlock) {
        self.block = block
        _newName = State(initialValue: block.name)
        _newCurrency = State(initialValue: Currency(rawValue: block.currency) ?? .usd)
    }
    
    var isCurrencyChanged: Bool {
        newCurrency.rawValue != block.currency
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(uiColor: .systemBackground).ignoresSafeArea()
                
                VStack(spacing: 25) {
                    nameSection
                    currencySection
                    
                    if isCurrencyChanged {
                        exchangeRateSection
                    }
                    
                    Spacer()
                    saveButton
                }
                .padding(20)
                .animation(.spring(response: 0.4, dampingFraction: 0.8), value: newCurrency)
            }
            .navigationTitle("Edit Block")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }.foregroundColor(.gray)
                }
            }
        }
    }
}

// MARK: - UI Components
extension EditBlockView {
    
    private var nameSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("BLOCK NAME")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.gray)
                .tracking(2)
                .padding(.horizontal, 5)
            
            TextField("Name", text: $newName)
                .font(.system(size: 18, weight: .regular))
                .padding()
                .background(colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.05))
                .cornerRadius(20)
                .foregroundColor(.primary)
        }
    }
    
    private var currencySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("CURRENCY")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.gray)
                .tracking(2)
                .padding(.horizontal, 5)
            
            Picker("Currency", selection: $newCurrency) {
                ForEach(Currency.allCases, id: \.self) { curr in
                    Text(curr.rawValue).tag(curr)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: newCurrency) { _, newValue in
                
                if newValue.rawValue != block.currency {
                    if let oldCurr = Currency(rawValue: block.currency) {
                        let defaultRate = oldCurr.defaultRate(to: newValue)
                        exchangeRateString = String(format: "%.2f", defaultRate)
                    }
                }
            }
        }
    }
    
    private var exchangeRateSection: some View {
        VStack(alignment: .leading, spacing: 15) {
            Divider().background(Color.secondary.opacity(0.2)).padding(.vertical, 10)
            
            Text("EXCHANGE RATE")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(currentTheme.accentColor)
                .tracking(2)
                .padding(.horizontal, 5)
            
            HStack {
                Text("1 \(block.currency) = ")
                    .foregroundColor(.gray)
                    .font(.system(size: 16, weight: .medium))
                
                TextField("Rate", text: $exchangeRateString)
                    .keyboardType(.decimalPad)
                    .padding(.vertical, 12)
                    .padding(.horizontal, 15)
                    .background(colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.05))
                    .cornerRadius(12)
                    .foregroundColor(currentTheme.accentColor)
                    .multilineTextAlignment(.center)
                
                Text(newCurrency.rawValue)
                    .foregroundColor(.primary)
                    .font(.system(size: 16, weight: .bold))
            }
            
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "info.circle.fill")
                    .foregroundColor(.gray)
                Text("Changing the currency will convert all past transactions in this block using this coefficient. We use approximate rates, feel free to adjust it manually.")
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
                    .lineSpacing(3)
            }
            .padding(.top, 5)
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
    
    private var saveButton: some View {
        Button(action: saveChanges) {
            Text("Save Changes")
                .font(.headline)
                .foregroundColor(newName.isEmpty ? .gray : (colorScheme == .dark ? .black : .white))
                .frame(maxWidth: .infinity)
                .frame(height: 55)
                .background(newName.isEmpty ? Color.secondary.opacity(0.2) : currentTheme.accentColor)
                .cornerRadius(30)
        }
        .disabled(newName.isEmpty)
        .animation(.easeInOut(duration: 0.2), value: newName.isEmpty)
    }
}

// MARK: - Logic of Saving
extension EditBlockView {
    private func saveChanges() {
        block.name = newName
        
        if isCurrencyChanged {
            let safeRateString = exchangeRateString.replacingOccurrences(of: ",", with: ".")
            
            if let rate = Double(safeRateString), rate > 0 {
                for transaction in block.transactions {
                    let newAmount = Double(transaction.amount) * rate
                    transaction.amount = Int(round(newAmount))
                }
                block.currency = newCurrency.rawValue
            }
        }
        
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
        dismiss()
    }
}
