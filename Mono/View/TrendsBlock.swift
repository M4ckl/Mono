import SwiftUI

// MARK: - Карточка Тренда
struct TrendBlockCard: View {
    let block: SpendingBlock
    let selectedDate: Date
    let isExpanded: Bool
    let onTap: () -> Void
    
    // Фильтр транзакций за месяц
    var monthlyTransactions: [ExpenseTransaction] {
        let start = selectedDate.startOfMonth
        let end = selectedDate.endOfMonth
        return block.transactions.filter { $0.date >= start && $0.date <= end }
    }
    
    var totalMonthAmount: Int {
        monthlyTransactions.reduce(0) { $0 + $1.amount }
    }
    
    // Аналитика
    var analysis: TrendAnalysis {
        let days = Calendar.current.range(of: .day, in: .month, for: selectedDate)?.count ?? 30
        return TrendAnalysis.calculate(transactions: monthlyTransactions, daysInPeriod: days)
    }
    
    var body: some View {
        VStack(spacing: 0) {
            Button(action: onTap) {
                ZStack {
                    Color(white: 0.1)
                    Text(block.name.uppercased())
                        .font(.system(size: 14, weight: .bold)).tracking(2).foregroundColor(.white)
                }
                .frame(height: 60)
            }
            
            if isExpanded {
                VStack(spacing: 25) {
                    Divider().background(Color.white.opacity(0.1))
                    
                    // 1. Формулы
                    HStack(spacing: 10) {
                        AnalysisBlock(label: "NEEDS", amount: analysis.needs)
                        AnalysisBlock(label: "WANTS", amount: analysis.wants)
                        AnalysisBlock(label: "EXTRA", amount: analysis.extra)
                    }
                    .transition(.opacity)
                    
                    // 2. Total
                    HStack {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("TOTAL SPENT").font(.caption).bold().foregroundColor(.gray)
                            Text("\(totalMonthAmount) \(block.currency)")
                                .font(.system(size: 32, weight: .bold, design: .rounded)).foregroundColor(.white)
                        }
                        Spacer()
                    }
                    
                    // 3. Недельный График (Столбцы)
                    WeeklyChart(transactions: monthlyTransactions, selectedDate: selectedDate)
                        .padding(.top, 10)
                }
                .padding(20)
                .background(Color(white: 0.1))
            }
        }
        .cornerRadius(20)
        .clipped()
    }
}
