import SwiftUI
import SwiftData

struct TrendsView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) var colorScheme
    @Query(sort: \SpendingBlock.name) var blocks: [SpendingBlock]
    
    @State private var viewModel = TrendsViewModel()
    @Namespace private var animation
    
    private var accentColor: Color {
        colorScheme == .dark ? .white : .black
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(colorScheme == .dark ? .black : Color("F1F1F1"))
                    .ignoresSafeArea(.all)
                
                VStack(spacing: 0) {
                    Spacer().frame(height: 20)
                    monthPickerSection
                    
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 16) {
                            ForEach(blocks) { block in
                                TrendBlockCard(
                                    block: block,
                                    selectedDate: viewModel.currentMonth,
                                    isExpanded: viewModel.expandedBlockId == block.id,
                                    onTap: { viewModel.toggleBlock(block.id) }
                                )
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 50)
                    }
                }
            }
            .toolbar { topToolbar }
            .navigationBarTitleDisplayMode(.inline)
            .onAppear(perform: viewModel.setupMonths)
        }
    }
    
    private var monthPickerSection: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 30)
                .foregroundStyle(colorScheme == .dark ? .black.opacity(0.1) : .gray.opacity(0.1))
                .glassEffect(.clear)
            
            GeometryReader { geo in
                let availableWidth = geo.size.width
                
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: 0) {
                            ForEach(viewModel.monthsList, id: \.self) { monthDate in
                                let isSelected = Calendar.current.isDate(monthDate, equalTo: viewModel.currentMonth, toGranularity: .month)
                                
                                monthPill(date: monthDate, isSelected: isSelected)
                                    .id(monthDate)
                                    .onTapGesture {
                                        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                                            viewModel.currentMonth = monthDate
                                        }
                                    }
                            }
                        }
                        .padding(.horizontal, availableWidth / 2 - 60)
                    }
                    .onChange(of: viewModel.currentMonth) { _, newValue in
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                            proxy.scrollTo(newValue, anchor: .center)
                        }
                    }
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                            proxy.scrollTo(viewModel.currentMonth, anchor: .center)
                        }
                    }
                }
            }
        }
        .frame(height: 55)
        .padding(.horizontal, 20)
        .padding(.bottom, 30)
    }
    
    private func monthPill(date: Date, isSelected: Bool) -> some View {
        ZStack {
            if isSelected {
                Capsule()
                    .frame(height: 40)
                    .foregroundStyle(colorScheme == .dark ? .black.opacity(0.1) : .white)
                    .glassEffect(.clear.interactive())
                    .matchedGeometryEffect(id: "activeTab", in: animation)
                    .shadow(color: colorScheme == .light ? .black.opacity(0.05) : .clear, radius: 5)
            }
            Text(date.monthYearString().capitalized)
                .font(.system(size: 16, weight: isSelected ? .bold : .medium, design: .rounded))
                .foregroundColor(isSelected ? .primary : .secondary.opacity(0.5))
                .padding(.vertical, 12)
                .padding(.horizontal, 20)
                .fixedSize()
        }
    }
    
    @ToolbarContentBuilder
    private var topToolbar: some ToolbarContent {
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
                    .foregroundColor(accentColor)
            }
        }
    }
}
