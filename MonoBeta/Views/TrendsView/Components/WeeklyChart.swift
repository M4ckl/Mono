import SwiftUI
import Charts

struct WeeklyChart: View {
    let transactions: [ExpenseTransaction]
    let selectedDate: Date
    
    @Environment(\.colorScheme) var colorScheme
    @State private var viewModel = ChartViewModel()
    
    private var accentColor: Color {
        colorScheme == .dark ? .white : .black
    }
    
    var body: some View {
        VStack(spacing: 15) {
            if let activeWeek = viewModel.selectedWeek {
                dailyChart(for: activeWeek)
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .trailing).combined(with: .opacity)
                    ))
            } else {
                weeklyChart
                    .transition(.asymmetric(
                        insertion: .move(edge: .leading).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
            }
        }
    }
    
    private var weeklyChart: some View {
        let data = viewModel.getWeeklyData(from: transactions, for: selectedDate)
        
        return VStack(spacing: 15) {
            Chart(data) { item in
                BarMark(
                    x: .value("Week", "W\(item.weekNumber)"),
                    y: .value("Amount", item.amount)
                )
                .foregroundStyle(item.isFuture ? Color.secondary.opacity(0.1) : accentColor)
                .cornerRadius(4)
                .annotation(position: .top) {
                    if !item.isFuture && item.amount > 0 {
                        Text(item.amount.formatted(.number.precision(.fractionLength(0...1))))
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(.secondary)
                    }
                }
            }
            .chartYAxis(.hidden)
            .chartXAxis(.hidden)
            .frame(height: 100)
            .overlay(
                GeometryReader { _ in
                    HStack(spacing: 0) {
                        ForEach(data) { item in
                            Color.black.opacity(0.001)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    if !item.isFuture { viewModel.selectWeek(item.weekNumber) }
                                }
                        }
                    }
                }
            )
            
            Divider().background(Color.primary.opacity(0.1))
            
            HStack {
                ForEach(data) { item in
                    Text("\(item.weekNumber)")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(item.isFuture ? .secondary.opacity(0.3) : .primary)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }
    
    private func dailyChart(for week: Int) -> some View {
        let data = viewModel.getDailyData(from: transactions, for: selectedDate, weekNumber: week)
        
        return VStack(alignment: .leading, spacing: 15) {
            Button(action: { viewModel.selectWeek(nil) }) {
                Text("← Back to monthly view")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
            }
            .padding(.bottom, 5)
            
            Chart(data) { item in
                BarMark(
                    x: .value("Day", item.weekdayName),
                    y: .value("Amount", item.isFuture ? 0 : item.amount)
                )
                .foregroundStyle(item.isFuture ? Color.secondary.opacity(0.1) : accentColor)
                .cornerRadius(4)
                .annotation(position: .top) {
                    if !item.isFuture && item.amount > 0 {
                        Text(item.amount.formatted(.number.precision(.fractionLength(0...1))))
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
                ForEach(data) { item in
                    Text(item.weekdayName)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(item.amount == 0 || item.isFuture ? .secondary.opacity(0.3) : .primary)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }
}

