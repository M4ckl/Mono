import SwiftUI
import Charts

struct WeeklyChart: View {
    let transactions: [ExpenseTransaction]
    let selectedDate: Date
    
    @AppStorage("appTheme") private var currentTheme: AppTheme = .mono
    @Environment(\.colorScheme) var colorScheme
    @State private var selectedWeek: Int? = nil
    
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
    
    func getDailyData(for weekNumber: Int) -> [DayData] {
        let calendar = Calendar.current
        let startOfMonth = selectedDate.startOfMonth
        let endOfMonth = selectedDate.endOfMonth
        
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
        let weekStart = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: target))!
        
        var data: [DayData] = []
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.dateFormat = "EEE"
        
        for i in 0..<7 {
            let dayDate = calendar.date(byAdding: .day, value: i, to: weekStart)!
            let isFuture = calendar.startOfDay(for: dayDate) > calendar.startOfDay(for: Date())
            let dayTx = transactions.filter { calendar.isDate($0.date, inSameDayAs: dayDate) }
            let total = dayTx.reduce(0) { $0 + $1.amount }
            let name = formatter.string(from: dayDate).uppercased()
            data.append(DayData(weekdayName: name, date: dayDate, amount: total, isFuture: isFuture))
        }
        return data
    }
    
    var body: some View {
        VStack(spacing: 15) {
            if let activeWeek = selectedWeek {
                VStack(alignment: .leading, spacing: 15) {
                    Button(action: {
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                            selectedWeek = nil
                        }
                    }) {
                        Text("← Back to monthly view")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.secondary)
                    }
                    .padding(.bottom, 5)
                    
                    let dailyData = getDailyData(for: activeWeek)
                    
                    Chart(dailyData) { item in
                        BarMark(
                            x: .value("Day", item.weekdayName),
                            y: .value("Amount", item.isFuture ? 0 : item.amount)
                        )
                        .foregroundStyle(item.isFuture ? Color.secondary.opacity(0.1) : currentTheme.accentColor)
                        .cornerRadius(4)
                        .annotation(position: .top) {
                            if !item.isFuture && item.amount > 0 {
                                Text("\(item.amount)")
                                    .font(.system(size: 8, weight: .bold))
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .chartYAxis(.hidden)
                    .chartXAxis(.hidden)
                    .frame(height: 100)
                    
                    Divider().background(Color.primary.opacity(0.1))
                    
                    HStack {
                        ForEach(dailyData) { item in
                            Text(item.weekdayName)
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(item.amount == 0 || item.isFuture ? .secondary.opacity(0.3) : .primary)
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
                .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .move(edge: .trailing).combined(with: .opacity)))
                
            } else {
                VStack(spacing: 15) {
                    Chart(weeklyData) { item in
                        BarMark(
                            x: .value("Week", "W\(item.weekNumber)"),
                            y: .value("Amount", item.amount)
                        )
                        .foregroundStyle(item.isFuture ? Color.secondary.opacity(0.1) : currentTheme.accentColor)
                        .cornerRadius(4)
                        .annotation(position: .top) {
                            if !item.isFuture && item.amount > 0 {
                                Text("\(item.amount)")
                                    .font(.system(size: 8, weight: .bold))
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .chartYAxis(.hidden)
                    .chartXAxis(.hidden)
                    .frame(height: 100)
                    .overlay(
                        GeometryReader { geo in
                            HStack(spacing: 0) {
                                ForEach(weeklyData) { item in
                                    Color.black.opacity(0.001)
                                        .contentShape(Rectangle())
                                        .onTapGesture {
                                            if !item.isFuture && StoreManager.shared.isPremium {
                                                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                                                    selectedWeek = item.weekNumber
                                                }
                                            } else if !item.isFuture && !StoreManager.shared.isPremium {
                                                let generator = UINotificationFeedbackGenerator()
                                                generator.notificationOccurred(.warning)
                                            }
                                        }
                                }
                            }
                        }
                    )
                    
                    Divider().background(Color.primary.opacity(0.1))
                    
                    HStack {
                        ForEach(weeklyData) { item in
                            Text("\(item.weekNumber)")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(item.isFuture ? .secondary.opacity(0.3) : .primary)
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
                .transition(.asymmetric(insertion: .move(edge: .leading).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity)))
            }
        }
    }
}

struct AnalysisBlock: View {
    let label: String
    let amount: Int
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        VStack(spacing: 6) {
            Text(label)
                .font(.system(size: 9, weight: .bold))
                .foregroundColor(.secondary)
            
            Text("\(amount)")
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundColor(.primary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.05))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.primary.opacity(0.1), lineWidth: 1)
        )
    }
}
