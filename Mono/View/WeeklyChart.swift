import SwiftUI
import Charts // ОБЯЗАТЕЛЬНО ДЛЯ ГРАФИКОВ

// MARK: - График по неделям (Bar Chart)
struct WeeklyChart: View {
    let transactions: [ExpenseTransaction]
    let selectedDate: Date
    
    struct WeekData: Identifiable {
        let id = UUID()
        let weekNumber: Int
        let amount: Int
        let isCurrent: Bool // Текущая неделя
    }
    
    var chartData: [WeekData] {
        let calendar = Calendar.current
        var data: [WeekData] = []
        let range = calendar.range(of: .weekOfMonth, in: .month, for: selectedDate)!
        
        let currentWeekOfYear = calendar.component(.weekOfYear, from: Date())
        
        for week in 1...range.count {
            // Ищем транзакции для этой недели месяца
            let weekTx = transactions.filter { calendar.component(.weekOfMonth, from: $0.date) == week }
            let total = weekTx.reduce(0) { $0 + $1.amount }
            
            // Проверяем, является ли эта неделя "текущей активной"
            // Упрощенная логика: Если есть траты - подсвечиваем, или если это сегодняшняя неделя
            let hasSpending = total > 0
            
            data.append(WeekData(weekNumber: week, amount: total, isCurrent: hasSpending))
        }
        return data
    }
    
    var body: some View {
        VStack(spacing: 15) {
            Chart(chartData) { item in
                BarMark(
                    x: .value("Week", "W\(item.weekNumber)"),
                    y: .value("Amount", item.amount)
                )
                .foregroundStyle(item.isCurrent ? Color.white : Color.gray.opacity(0.3)) // Белый только активный
                .cornerRadius(4)
                .annotation(position: .top) {
                    if item.amount > 0 {
                        Text("\(item.amount)").font(.caption2).foregroundColor(.gray)
                    }
                }
            }
            .chartYAxis(.hidden)
            .chartXAxis(.hidden)
            .frame(height: 100)
            
            Divider().background(Color.white.opacity(0.1))
            
            // Подписи недель (1 2 3 4)
            HStack {
                ForEach(chartData) { item in
                    Text("\(item.weekNumber)")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(item.isCurrent ? .white : .gray.opacity(0.3)) // Подсветка цифры
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }
}

// MARK: - Блок Анализа (AnalysisBlock)
struct AnalysisBlock: View {
    let label: String
    let amount: Int
    
    var body: some View {
        VStack(spacing: 6) {
            Text(label)
                .font(.system(size: 9, weight: .bold))
                .foregroundColor(.gray)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            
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
