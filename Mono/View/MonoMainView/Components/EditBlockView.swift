import SwiftUI
import SwiftData

struct EditBlockView: View {
    @Environment(\.dismiss) var dismiss
    let block: SpendingBlock
    
    // Состояния для редактирования
    @State private var newName: String = ""
    @State private var newCurrency: String = ""
    @State private var exchangeRateString: String = "1.0"
    
    let currencies = ["USD", "EUR", "PLN"]
    
    // Инициализация начальными значениями
    init(block: SpendingBlock) {
        self.block = block
        _newName = State(initialValue: block.name)
        _newCurrency = State(initialValue: block.currency)
    }
    
    // Проверка, меняется ли валюта
    var isCurrencyChanged: Bool {
        newCurrency != block.currency
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(white: 0.05).ignoresSafeArea()
                
                VStack(spacing: 25) {
                    
                    // MARK: - Имя блока
                    VStack(alignment: .leading, spacing: 10) {
                        Text("BLOCK NAME")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.gray)
                            .tracking(2)
                            .padding(.horizontal, 5)
                        
                        TextField("Name", text: $newName)
                            .font(.system(size: 18, weight: .regular))
                            .padding()
                            .background(Color.white.opacity(0.05))
                            .cornerRadius(20)
                            .foregroundColor(.white)
                    }
                    
                    // MARK: - Валюта
                    VStack(alignment: .leading, spacing: 10) {
                        Text("CURRENCY")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.gray)
                            .tracking(2)
                            .padding(.horizontal, 5)
                        
                        Picker("Currency", selection: $newCurrency) {
                            ForEach(currencies, id: \.self) { curr in
                                Text(curr).tag(curr)
                            }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: newCurrency) { _, newValue in
                            // Подставляем примерный курс при смене валюты
                            if newValue != block.currency {
                                exchangeRateString = String(format: "%.2f", defaultExchangeRate(from: block.currency, to: newValue))
                            }
                        }
                    }
                    
                    // MARK: - Конвертация (Появляется только если валюта изменена)
                    if isCurrencyChanged {
                        VStack(alignment: .leading, spacing: 15) {
                            Divider().background(Color.white.opacity(0.1)).padding(.vertical, 10)
                            
                            Text("EXCHANGE RATE")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.orange)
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
                                    .background(Color.white.opacity(0.05))
                                    .cornerRadius(12)
                                    .foregroundColor(.orange)
                                    .multilineTextAlignment(.center)
                                
                                Text(newCurrency)
                                    .foregroundColor(.white)
                                    .font(.system(size: 16, weight: .bold))
                            }
                            
                            // Предупреждение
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
                    
                    Spacer()
                    
                    // MARK: - Кнопка сохранения
                    Button(action: saveChanges) {
                        Text("Save Changes")
                            .font(.headline)
                            .foregroundColor(newName.isEmpty ? Color.white.opacity(0.3) : .black)
                            .frame(maxWidth: .infinity)
                            .frame(height: 55)
                            .background(newName.isEmpty ? Color(white: 0.15) : Color.white)
                            .cornerRadius(30)
                    }
                    .disabled(newName.isEmpty)
                    .animation(.easeInOut(duration: 0.2), value: newName.isEmpty)
                }
                .padding(20)
                .animation(.spring(response: 0.4, dampingFraction: 0.8), value: newCurrency)
            }
            .navigationTitle("Edit Block")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(.gray)
                }
            }
        }
    }
    
    // MARK: - Логика
    
    private func saveChanges() {
        // 1. Обновляем имя
        block.name = newName
        
        // 2. Если валюта поменялась, конвертируем историю
        if isCurrencyChanged {
            // Меняем запятую на точку для правильного парсинга Double
            let safeRateString = exchangeRateString.replacingOccurrences(of: ",", with: ".")
            
            if let rate = Double(safeRateString), rate > 0 {
                // Пересчитываем каждую транзакцию
                for transaction in block.transactions {
                    let newAmount = Double(transaction.amount) * rate
                    // Поскольку у тебя amount это Int, округляем до целого
                    transaction.amount = Int(round(newAmount))
                }
                // Меняем валюту блока
                block.currency = newCurrency
            }
        }
        
        // Вибрация и закрытие
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
        dismiss()
    }
    
    // Примерные базовые курсы для удобства пользователя
    private func defaultExchangeRate(from oldCurr: String, to newCurr: String) -> Double {
        let pair = "\(oldCurr)-\(newCurr)"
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
