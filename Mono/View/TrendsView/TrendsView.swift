import SwiftUI
import SwiftData
import Charts

struct TrendsView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) var colorScheme
    @Query(sort: \SpendingBlock.name) var blocks: [SpendingBlock]
    @AppStorage("appTheme") private var currentTheme: AppTheme = .mono
    
    @State private var currentMonth: Date = Date().startOfMonth
    @State private var monthsList: [Date] = []
    @Namespace private var animation
    @State private var expandedBlockId: UUID? = nil
    
    private let calendar = Calendar.current
    
    var body: some View {
        NavigationStack {
            ZStack {
                BackgroundView()
                    .ignoresSafeArea(.all)
                
                VStack(spacing: 0) {
                    Spacer().frame(height: 20)
                    
                    ZStack {
                        RoundedRectangle(cornerRadius: 30)
                            .foregroundStyle(colorScheme == .dark ? .black.opacity(0.1) : .gray.opacity(0.1))
                            .glassEffect(.clear)
                        
                        GeometryReader { geo in
                            let availableWidth = geo.size.width
                            ScrollViewReader { proxy in
                                ScrollView(.horizontal, showsIndicators: false) {
                                    LazyHStack(spacing: 0) {
                                        ForEach(monthsList, id: \.self) { monthDate in
                                            let isSelected = calendar.isDate(monthDate, equalTo: currentMonth, toGranularity: .month)
                                            ZStack {
                                                if isSelected {
                                                    Capsule()
                                                        .frame(height: 40)
                                                        .foregroundStyle(colorScheme == .dark ? .black.opacity(0.1) : .white)
                                                        .glassEffect(.clear.interactive())
                                                        .matchedGeometryEffect(id: "activeTab", in: animation)
                                                        .shadow(color: colorScheme == .light ? .black.opacity(0.05) : .clear, radius: 5)
                                                }
                                                Text(monthDate.monthYearString().capitalized)
                                                    .font(.system(size: 16, weight: isSelected ? .bold : .medium, design: .rounded))
                                                    .foregroundColor(isSelected ? .primary : .secondary.opacity(0.5))
                                                    .padding(.vertical, 12)
                                                    .padding(.horizontal, 20)
                                                    .fixedSize()
                                            }
                                            .id(monthDate)
                                            .onTapGesture {
                                                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                                                    currentMonth = monthDate
                                                }
                                            }
                                        }
                                    }
                                    .padding(.horizontal, availableWidth / 2 - 60)
                                }
                                .onChange(of: currentMonth) { _, newValue in
                                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                                        proxy.scrollTo(newValue, anchor: .center)
                                    }
                                }
                                .onAppear {
                                    if monthsList.isEmpty { generateMonths() }
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                                        proxy.scrollTo(currentMonth, anchor: .center)
                                    }
                                }
                            }
                        }
                    }
                    .frame(height: 55)
                    .clipShape(RoundedRectangle(cornerRadius: 30))
                    .padding(.horizontal, 20)
                    .padding(.bottom, 30)
                    
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 16) {
                            ForEach(blocks) { block in
                                TrendBlockCard(
                                    block: block,
                                    selectedDate: currentMonth,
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
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("TRENDS")
                        .font(.system(size: 16, weight: .bold))
                        .tracking(2)
                        .foregroundColor(.primary)
                }
                
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: { dismiss() }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(currentTheme.accentColor)
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
    }
    
    func generateMonths() {
        let now = Date()
        guard let start = calendar.date(byAdding: .year, value: -2, to: now),
              let end = calendar.date(byAdding: .month, value: 6, to: now) else { return }
        var date = start
        var res: [Date] = []
        let components = calendar.dateComponents([.year, .month], from: date)
        date = calendar.date(from: components)!
        while date <= end {
            res.append(date)
            date = calendar.date(byAdding: .month, value: 1, to: date)!
        }
        monthsList = res
        let currentComponents = calendar.dateComponents([.year, .month], from: now)
        if let current = calendar.date(from: currentComponents) {
            currentMonth = current
        }
    }
}
