import SwiftUI
import SwiftData
import Charts

struct TrendsView: View {
    @Environment(\.dismiss) var dismiss
    @Query(sort: \SpendingBlock.name) var blocks: [SpendingBlock]
    
    // Выбранная дата (по умолчанию текущий месяц)
    @State private var selectedDate = Date()
    @State private var showDatePicker = false
    
    // Какой блок сейчас открыт (только один может быть открыт)
    @State private var expandedBlockId: UUID? = nil
    
    var body: some View {
        NavigationStack {
            ZStack {
                // Фон
                Color.black.ignoresSafeArea()
                
                VStack(spacing: 25) {
                    // MARK: - Выбор даты (Компактный блок)
                    Button(action: { showDatePicker = true }) {
                        HStack(spacing: 8) {
                            Image(systemName: "calendar")
                                .font(.system(size: 14))
                            Text(monthYearString(from: selectedDate).uppercased())
                                .font(.system(size: 14, weight: .bold))
                                .tracking(1)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Color(white: 0.1))
                        .cornerRadius(20)
                        .overlay(
                            RoundedRectangle(cornerRadius: 20)
                                .stroke(Color.white.opacity(0.1), lineWidth: 1)
                        )
                    }
                    .padding(.top, 10)
                    
                    // MARK: - Список блоков
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 16) {
                            ForEach(blocks) { block in
                                TrendBlockCard(
                                    block: block,
                                    selectedDate: selectedDate,
                                    isExpanded: expandedBlockId == block.id,
                                    onTap: {
                                        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                                            if expandedBlockId == block.id {
                                                expandedBlockId = nil
                                            } else {
                                                expandedBlockId = block.id
                                            }
                                        }
                                    }
                                )
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 50)
                    }
                }
            }
            // MARK: - Toolbar как в MonoMainView
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("TRENDS")
                        .font(.system(size: 16, weight: .bold))
                        .tracking(2)
                        .foregroundColor(.white)
                }
                
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: { dismiss() }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(.white)
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(Color(white: 0.15)))
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            // Sheet для выбора даты
            .sheet(isPresented: $showDatePicker) {
                VStack {
                    DatePicker("Select Month", selection: $selectedDate, displayedComponents: .date)
                        .datePickerStyle(.graphical)
                        .colorScheme(.dark)
                        .padding()
                    
                    Button("Done") { showDatePicker = false }
                        .foregroundColor(.white)
                        .padding()
                }
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
            }
        }
    }
    
    func monthYearString(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        return formatter.string(from: date)
    }
}

struct TrendBlockCard: View {
    let block: SpendingBlock
    let selectedDate: Date
    let isExpanded: Bool
    let onTap: () -> Void
    
    // Получаем транзакции только за выбранный месяц
    var monthlyTransactions: [ExpenseTransaction] {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.year, .month], from: selectedDate)
        guard let startOfMonth = calendar.date(from: components),
              let endOfMonth = calendar.date(byAdding: .month, value: 1, to: startOfMonth) else { return [] }
        
        return block.transactions.filter { $0.date >= startOfMonth && $0.date < endOfMonth }.sorted(by: { $0.date < $1.date })
    }
    
    var totalMonthAmount: Int {
        monthlyTransactions.reduce(0) { $0 + $1.amount }
    }
    
    // Логика: Достаточно ли данных (прошло ли 7 дней с первой транзакции вообще)
    var isDataSufficient: Bool {
        guard let firstTx = block.transactions.sorted(by: { $0.date < $1.date }).first else { return false }
        let days = Calendar.current.dateComponents([.day], from: firstTx.date, to: Date()).day ?? 0
        return days >= 7
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // MARK: - Заголовок (Всегда виден)
            Button(action: onTap) {
                ZStack {
                    Color(white: 0.1)
                    
                    // Название СТРОГО по центру
                    Text(block.name.uppercased())
                        .font(.system(size: 14, weight: .bold))
                        .tracking(2)
                        .foregroundColor(.white)
                }
                .frame(height: 60)
            }
            
            // MARK: - Развернутый контент
            if isExpanded {
                VStack(spacing: 25) {
                    Divider().background(Color.white.opacity(0.1))
                    
                    // 1. Блок Формул (50/30/20)
                    if isDataSufficient {
                        HStack(spacing: 10) {
                            // Формулы считаются от общей суммы трат
                            AnalysisBlock(label: "NEEDS (50%)", amount: Int(Double(totalMonthAmount) * 0.5))
                            AnalysisBlock(label: "WANTS (30%)", amount: Int(Double(totalMonthAmount) * 0.3))
                            AnalysisBlock(label: "EXTRA (20%)", amount: Int(Double(totalMonthAmount) * 0.2))
                        }
                        .transition(.opacity)
                    } else {
                        // Сообщение, если данных мало
                        HStack(spacing: 10) {
                            Image(systemName: "hourglass")
                                .foregroundColor(.gray)
                            Text("Gathering trend data... Need 7 days")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(.gray)
                        }
                        .padding(.vertical, 10)
                    }
                    
                    // 2. Итого потрачено (Слева)
                    HStack {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("TOTAL SPENT")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.gray)
                                .tracking(1)
                            Text("\(totalMonthAmount) \(block.currency)")
                                .font(.system(size: 32, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 5)
                    
                    // 3. Line Chart (График с точками и линиями)
                    if !monthlyTransactions.isEmpty {
                        Chart {
                            ForEach(monthlyTransactions) { tx in
                                // Линия, соединяющая точки
                                LineMark(
                                    x: .value("Day", tx.date, unit: .day),
                                    y: .value("Amount", tx.amount)
                                )
                                .interpolationMethod(.catmullRom) // Плавные линии
                                .foregroundStyle(.white)
                                .lineStyle(StrokeStyle(lineWidth: 2))
                                
                                // Сами точки
                                PointMark(
                                    x: .value("Day", tx.date, unit: .day),
                                    y: .value("Amount", tx.amount)
                                )
                                .foregroundStyle(.white)
                                .symbolSize(30) // Размер точки
                            }
                        }
                        .chartXAxis {
                            AxisMarks(values: .stride(by: .day)) { _ in
                                // Скрываем подписи дней для чистоты (или можно оставить)
                                // AxisValueLabel()
                            }
                        }
                        .chartYAxis(.hidden) // Скрываем ось Y
                        .frame(height: 120)
                        .padding(.horizontal, 5)
                    } else {
                        Text("No spending history")
                            .font(.caption)
                            .foregroundColor(.gray)
                            .frame(height: 80)
                    }
                }
                .padding(20)
                .background(Color(white: 0.1))
            }
        }
        .cornerRadius(20)
        .clipped()
    }
}

// Компонент для формулы
struct AnalysisBlock: View {
    let label: String
    let amount: Int
    
    var body: some View {
        VStack(spacing: 6) {
            Text(label)
                .font(.system(size: 9, weight: .bold))
                .foregroundColor(.gray)
            Text("\(amount)")
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundColor(.white)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color.white.opacity(0.05))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.white.opacity(0.1), lineWidth: 1)
        )
    }
}
