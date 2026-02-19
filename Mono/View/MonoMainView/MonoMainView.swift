import SwiftUI
import SwiftData

struct MonoMainView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \SpendingBlock.name) private var blocks: [SpendingBlock]
    
    @State private var isExpanded = false
    @State private var showCreateBlock = false
    @State private var showAddExpense = false
    @State private var showNoBlocksAlert = false
    @State private var showTrends = false
    @State private var showDeleteToast = false
    @State private var showDebugger = false // Для дебаггера

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                Color.black.ignoresSafeArea()
                
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        ForEach(blocks) { block in
                            SpendingCard(block: block) {
                                deleteBlockWithToast(block)
                            }
                        }
                    }
                    .padding(.top, -10)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 100)
                }
                
                if isExpanded {
                    Color.black.opacity(0.4).ignoresSafeArea().onTapGesture { closeMenu() }
                }
                
                HStack {
                    // Кнопка TRENDS
                    Button(action: { showTrends = true }) {
                        Image(systemName: "chart.line.uptrend.xyaxis")
                            .font(.system(size: 20))
                            .frame(width: 56, height: 56)
                            .foregroundStyle(.white)
                    }
                    .glassEffect(.clear.interactive())
                    .fullScreenCover(isPresented: $showTrends) {
                        TrendsView()
                    }
                    
                    Spacer()
                    
                    // FAB MENU
                    PlusMenuFAB(
                        isExpanded: $isExpanded,
                        hasBlocks: !blocks.isEmpty,
                        canCreateMore: blocks.count < 3, // ЛОГИКА: Максимум 3 блока
                        onCreateBlock: {
                            isExpanded = false
                            showCreateBlock = true
                        },
                        onAddExpense: {
                            if blocks.isEmpty {
                                isExpanded = false
                                showNoBlocksAlert = true
                            } else {
                                isExpanded = false
                                showAddExpense = true
                            }
                        }
                    )
                }
                .padding(.horizontal, 25)
                .padding(.bottom, 10)
                
                // Toast Notification
                if showDeleteToast {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill").foregroundColor(.green)
                        Text("Deleted").font(.system(size: 14, weight: .medium)).foregroundColor(.white)
                    }
                    .padding(.horizontal, 16).padding(.vertical, 12)
                    .background(Capsule().fill(Color(white: 0.15)))
                    .padding(.bottom, 10).zIndex(100)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: { showDebugger = true }) {
                        Image(systemName: "ladybug.fill")
                            .font(.system(size: 20))
                            .foregroundColor(.white.opacity(0.2))
                    }
                }
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 2) {
                        Text("TODAY").font(.system(size: 16, weight: .bold)).tracking(2).foregroundColor(.white)
                        Text(Date().formatted(.dateTime.day().month().year())) // Реальная дата
                            .font(.system(size: 12)).foregroundColor(.gray)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Image(systemName: "gear").font(.system(size: 20, weight: .light)).foregroundColor(.white)
                }
            }
            .sheet(isPresented: $showDebugger) { DebugView().presentationDetents([.medium]) }
            .sheet(isPresented: $showCreateBlock) {
                CreateBlockView { newBlock in modelContext.insert(newBlock) }
                    .presentationDetents([.fraction(0.5)]).presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showAddExpense) {
                AddExpenseView()
                    .presentationDetents([.fraction(0.6)]).presentationDragIndicator(.visible)
            }
            .alert("No Blocks Found", isPresented: $showNoBlocksAlert) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("Please create a spending block first to add expenses.")
            }
        }
    }
    
    private func closeMenu() { withAnimation(.spring()) { isExpanded = false } }
    private func deleteBlockWithToast(_ block: SpendingBlock) {
        modelContext.delete(block)
        withAnimation(.spring()) { showDeleteToast = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { withAnimation { showDeleteToast = false } }
    }
}

// MARK: - Обновленный FAB с проверкой лимитов
private struct PlusMenuFAB: View {
    @Binding var isExpanded: Bool
    var hasBlocks: Bool
    var canCreateMore: Bool // Проверка на < 3
    var onCreateBlock: () -> Void
    var onAddExpense: () -> Void
    
    private let size: CGFloat = 56
    
    var body: some View {
        ZStack(alignment: .bottom) {
            // Кнопка "Block"
            if canCreateMore { // Показываем, только если блоков < 3
                Button(action: onCreateBlock) {
                    Circle().fill(.white.opacity(0))
                        .overlay(Image(systemName: "square.grid.2x2").foregroundColor(.white))
                        .frame(width: size, height: size)
                }
                .glassEffect(.clear.interactive())
                .offset(y: isExpanded ? -((size + 16) * 2) : 0)
                .scaleEffect(isExpanded ? 1 : 0.3)
                .opacity(isExpanded ? 1 : 0)
            }
            
            // Кнопка "Expense"
            Button(action: onAddExpense) {
                Circle().fill(.white.opacity(0))
                    .overlay(Image(systemName: "creditcard")
                        .foregroundColor(hasBlocks ? .white : .gray)) // Серый, если нет блоков
                    .frame(width: size, height: size)
            }
            .glassEffect(.clear.interactive())
            .offset(y: isExpanded ? -(size + 16) : 0)
            .scaleEffect(isExpanded ? 1 : 0.3)
            .opacity(isExpanded ? 1 : 0)
            .disabled(!hasBlocks) // Блокируем, если нет блоков

            // Основная кнопка Плюс
            Button {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { isExpanded.toggle() }
            } label: {
                Circle().fill(.white.opacity(0))
                    .overlay(
                        Image(systemName: "plus")
                            .font(.system(size: 22))
                            .rotationEffect(.degrees(isExpanded ? 45 : 0))
                            .foregroundColor(.white)
                    )
                    .frame(width: size, height: size)
            }
            .glassEffect(.clear.interactive())
        }
    }
}
