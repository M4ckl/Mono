import SwiftUI
import Charts // ОБЯЗАТЕЛЬНО ДЛЯ ГРАФИКОВ

// MARK: - График по неделям и дням (Drill-down)
struct WeeklyChart: View {
    let transactions: [ExpenseTransaction]
    let selectedDate: Date
    
    // Состояние: какая неделя сейчас открыта для детализации?
    // Если nil - показываем месяц. Если цифра (например, 2) - показываем дни 2-й недели.
    @State private var selectedWeek: Int? = nil
    
    // СТРУКТУРЫ ДАННЫХ
    struct WeekData: Identifiable {
        let id = UUID()
        let weekNumber: Int
        let amount: Int
        let isFuture: Bool
    }
    
    struct DayData: Identifiable {
        let id = UUID()
        let weekdayName: String
        let date: Date
        let amount: Int
        let isFuture: Bool
    }
    
    // ВЫЧИСЛЕНИЕ НЕДЕЛЬНОГО ГРАФИКА (1-5 недели)
    var weeklyData: [WeekData] {
        let calendar = Calendar.current
        var data: [WeekData] = []
        let range = calendar.range(of: .weekOfMonth, in: .month, for: selectedDate)!
        
        for week in 1...range.count {
            let weekTx = transactions.filter { calendar.component(.weekOfMonth, from: $0.date) == week }
            let total = weekTx.reduce(0) { $0 + $1.amount }
            
            var isFuture = false
            if selectedDate.startOfMonth > Date() {
                isFuture = true
            } else if selectedDate.startOfMonth < Date().startOfMonth {
                isFuture = false
            } else {
                let currentWeek = calendar.component(.weekOfMonth, from: Date())
                isFuture = week > currentWeek
            }
            
            data.append(WeekData(weekNumber: week, amount: total, isFuture: isFuture))
        }
        return data
    }
    
    // ВЫЧИСЛЕНИЕ ДНЕВНОГО ГРАФИКА ДЛЯ ВЫБРАННОЙ НЕДЕЛИ (Mon-Sun)
    func getDailyData(for weekNumber: Int) -> [DayData] {
        let calendar = Calendar.current
        let startOfMonth = selectedDate.startOfMonth
        let endOfMonth = selectedDate.endOfMonth
        
        // 1. Ищем любую дату, которая попадает в выбранную неделю
        var targetDateInWeek: Date? = nil
        var d = startOfMonth
        while d <= endOfMonth {
            if calendar.component(.weekOfMonth, from: d) == weekNumber {
                targetDateInWeek = d
                break
            }
            d = calendar.date(byAdding: .day, value: 1, to: d)!
        }
        
        guard let target = targetDateInWeek else { return [] }
        
        // 2. Находим начало этой недели (обычно Понедельник или Воскресенье в зависимости от региона)
        let weekStart = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: target))!
        
        var data: [DayData] = []
        
        // Форматтер для английских сокращений дней недели
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.dateFormat = "EEE" // Выдаст "Mon", "Tue", "Wed"
        
        // 3. Генерируем ровно 7 дней
        for i in 0..<7 {
            let dayDate = calendar.date(byAdding: .day, value: i, to: weekStart)!
            let isFuture = calendar.startOfDay(for: dayDate) > calendar.startOfDay(for: Date())
            
            // Считаем сумму только за этот конкретный день
            let dayTx = transactions.filter { calendar.isDate($0.date, inSameDayAs: dayDate) }
            let total = dayTx.reduce(0) { $0 + $1.amount }
            
            let name = formatter.string(from: dayDate).uppercased()
            data.append(DayData(weekdayName: name, date: dayDate, amount: total, isFuture: isFuture))
        }
        return data
    }
    
    // ОТОБРАЖЕНИЕ UI
    var body: some View {
        VStack(spacing: 15) {
            if let activeWeek = selectedWeek {
                // MARK: - DAILY VIEW (Детализация по дням)
                VStack(alignment: .leading, spacing: 15) {
                    
                    // Кнопка НАЗАД
                    Button(action: {
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                            selectedWeek = nil
                        }
                    }) {
                        Text("← Back to monthly view")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.gray)
                    }
                    .padding(.bottom, 5)
                    
                    let dailyData = getDailyData(for: activeWeek)
                    
                    // График дней
                    Chart(dailyData) { item in
                        BarMark(
                            x: .value("Day", item.weekdayName),
                            y: .value("Amount", item.isFuture ? 0 : item.amount)
                        )
                        .foregroundStyle(item.isFuture ? Color.gray.opacity(0.1) : Color.white)
                        .cornerRadius(4)
                        .annotation(position: .top) {
                            if !item.isFuture && item.amount > 0 {
                                Text("\(item.amount)")
                                    .font(.system(size: 8, weight: .bold))
                                    .foregroundColor(.gray)
                            }
                        }
                    }
                    .chartYAxis(.hidden)
                    .chartXAxis(.hidden)
                    .frame(height: 100)
                    
                    Divider().background(Color.white.opacity(0.1))
                    
                    // Подписи дней (MON, TUE, WED...)
                    HStack {
                        ForEach(dailyData) { item in
                            Text(item.weekdayName)
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(item.amount == 0 || item.isFuture ? .gray.opacity(0.3) : .white)
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
                .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .move(edge: .trailing).combined(with: .opacity)))
                
            } else {
                // MARK: - WEEKLY VIEW (Основной вид)
                VStack(spacing: 15) {
                    Chart(weeklyData) { item in
                        BarMark(
                            x: .value("Week", "W\(item.weekNumber)"),
                            y: .value("Amount", item.amount)
                        )
                        .foregroundStyle(item.isFuture ? Color.gray.opacity(0.1) : Color.white)
                        .cornerRadius(4)
                        .annotation(position: .top) {
                            if !item.isFuture && item.amount > 0 {
                                Text("\(item.amount)")
                                    .font(.system(size: 8, weight: .bold))
                                    .foregroundColor(.gray)
                            }
                        }
                    }
                    .chartYAxis(.hidden)
                    .chartXAxis(.hidden)
                    .frame(height: 100)
                    // НАЛОЖЕНИЕ ДЛЯ ОТСЛЕЖИВАНИЯ НАЖАТИЙ
                    .overlay(
                        GeometryReader { geo in
                            HStack(spacing: 0) {
                                ForEach(weeklyData) { item in
                                    Color.black.opacity(0.001) // Невидимый цвет для клика
                                        .contentShape(Rectangle())
                                        .onTapGesture {
                                            if !item.isFuture { // Разрешаем кликать только на прошедшие/текущие недели
                                                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                                                    selectedWeek = item.weekNumber
                                                }
                                            }
                                        }
                                }
                            }
                        }
                    )
                    
                    Divider().background(Color.white.opacity(0.1))
                    
                    // Подписи недель (1, 2, 3...)
                    HStack {
                        ForEach(weeklyData) { item in
                            Text("\(item.weekNumber)")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(item.isFuture ? .gray.opacity(0.3) : .white)
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
                .transition(.asymmetric(insertion: .move(edge: .leading).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity)))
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

