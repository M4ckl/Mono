import SwiftUI

struct TrendBlockCard: View {
    let block: SpendingBlock
    let selectedDate: Date
    let isExpanded: Bool
    let onTap: () -> Void
    
    @Environment(\.colorScheme) var colorScheme
    @AppStorage("appTheme") private var currentTheme: AppTheme = .mono
    
    var monthlyTransactions: [ExpenseTransaction] {
        let start = selectedDate.startOfMonth
        let end = selectedDate.endOfMonth
        return block.transactions.filter { $0.date >= start && $0.date <= end }
    }
    
    var totalMonthAmount: Int {
        monthlyTransactions.reduce(0) { $0 + $1.amount }
    }
    
    var analysis: TrendAnalysis {
        let days = Calendar.current.range(of: .day, in: .month, for: selectedDate)?.count ?? 30
        return TrendAnalysis.calculate(transactions: monthlyTransactions, daysInPeriod: days)
    }
    
    var body: some View {
        VStack(spacing: 0) {
            Button(action: onTap) {
                ZStack {
                    colorScheme == .dark ? Color(white: 0.1) : Color.white
                    Text(block.name.uppercased())
                        .font(.system(size: 14, weight: .bold)).tracking(2)
                        .foregroundColor(.primary)
                }
                .frame(height: 60)
            }
            
            if isExpanded {
                expandedContent
            }
        }
        .background(colorScheme == .dark ? Color(white: 0.1) : Color.white)
        .cornerRadius(30)
        .shadow(color: colorScheme == .light ? .black.opacity(0.05) : .clear, radius: 10, y: 5)
        .clipped()
    }
    
    private var expandedContent: some View {
        VStack(spacing: 25) {
            Divider().background(Color.primary.opacity(0.1))
            
            if StoreManager.shared.isPremium {
                HStack(spacing: 10) {
                    AnalysisBlock(label: "NEEDS", amount: analysis.needs)
                    AnalysisBlock(label: "WANTS", amount: analysis.wants)
                    AnalysisBlock(label: "EXTRA", amount: analysis.extra)
                }
            } else {
                NavigationLink(destination: PaywallView().navigationBarBackButtonHidden(true)) {
                    HStack {
                        Spacer()
                        Image(systemName: "lock.fill").font(.system(size: 14))
                        Text("Analytics available with Mono Plus")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                        Spacer()
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.05))
                    .cornerRadius(12)
                    .foregroundColor(currentTheme.accentColor)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(currentTheme.accentColor.opacity(0.2), lineWidth: 1)
                    )
                }
            }
            
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Text("TOTAL SPENT").font(.caption).bold().foregroundColor(.secondary)
                    Text("\(totalMonthAmount) \(block.currency)")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundColor(.primary)
                }
                Spacer()
            }
            
            WeeklyChart(transactions: monthlyTransactions, selectedDate: selectedDate)
                .padding(.top, 10)
        }
        .padding(20)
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
