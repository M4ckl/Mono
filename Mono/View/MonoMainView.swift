import SwiftUI
import SwiftData

struct MonoMainView: View {
    @Environment(\.modelContext) private var modelContext // Контекст базы данных
    @Query(sort: \SpendingBlock.name) private var blocks: [SpendingBlock]
    
    @State private var isExpanded = false
    @State private var showCreateBlock = false
    
    @State private var showAddExpense = false
    @State private var showNoBlocksAlert = false
    @State private var showTrends = false
    @State private var showDeleteToast = false
    @State private var showDebugger = false

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                // 1. Фон и основной контент
                Color.black.ignoresSafeArea()
                
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        ForEach(blocks) { block in
                            SpendingCard(block: block){
                                deleteBlockWithToast(block)
                            }
                        }
                    }
                    .padding(.top, -20)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 100) // Место для кнопок внизу
                }
                
                // 2. Затемнение при открытии меню
                if isExpanded {
                    Color.black.opacity(0.4)
                        .ignoresSafeArea()
                        .onTapGesture {
                            closeMenu()
                        }
                }

                // 3. Кастомная нижняя панель (вместо системного .bottomBar)
                HStack {
                    // Кнопка графика
                    Button(action: {
                        showTrends = true // Open Trends
                    }) {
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
                    
                    // Наш FAB теперь живет здесь
                    PlusMenuFAB(
                        isExpanded: $isExpanded,
                        onCreateBlock: {
                            isExpanded = false
                            showCreateBlock = true
                        },
                        onAddExpense: {
                            // Логика нажатия на "Credit Card"
                            if blocks.isEmpty {
                                // Если блоков нет, показываем ошибку и закрываем меню
                                isExpanded = false
                                showNoBlocksAlert = true
                            } else {
                                // Если блоки есть, открываем окно
                                isExpanded = false
                                showAddExpense = true
                            }
                        }
                    )
                }
                .padding(.horizontal, 25)
                // Регулируй под Safe Area
                
                if showDeleteToast {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                        Text("Deleted")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(
                        Capsule()
                            .fill(Color(white: 0.15))
                            .shadow(color: .black.opacity(0.3), radius: 10, y: 5)
                    )
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .padding(.bottom, 10) // Чуть выше кнопок
                    .zIndex(100) // Поверх всего
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    // КНОПКА ДЕБАГГЕРА
                    Button(action: { showDebugger = true }) {
                        Image(systemName: "ladybug.fill") // Иконка жука
                            .font(.system(size: 20))
                            .foregroundColor(.white.opacity(0.3)) // Полупрозрачная, чтобы не отвлекала
                    }
                }

                ToolbarItem(placement: .principal) {
                    VStack(spacing: 2) {
                        Text("TODAY")
                            .font(.system(size: 16, weight: .bold))
                            .tracking(2)
                            .foregroundColor(.white)
                        Text("21/10/2025") // Тут можно потом сделать реальную дату
                            .font(.system(size: 12))
                            .foregroundColor(.gray)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Image(systemName: "gear")
                        .font(.system(size: 20, weight: .light))
                        .foregroundColor(.white)
                }
            }
            // Добавляем вызов Sheet
            .sheet(isPresented: $showDebugger) {
                DebugView()
                    .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $showCreateBlock) {
                CreateBlockView { newBlock in
                    // Теперь мы получаем уже созданный объект из CreateBlockView
                    modelContext.insert(newBlock)
                    
                    // SwiftData автоматически сохраняет изменения,
                    // но можно вызвать сохранение явно, если нужно:
                    // try? modelContext.save()
                }
                .presentationDetents([.fraction(0.5)])
                .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showAddExpense) {
                AddExpenseView()
                    .presentationDetents([.fraction(0.6)]) // Чуть выше половины
                    .presentationDragIndicator(.visible)
            }
            // ALERT: Если нет блоков
            .alert("No Blocks Found", isPresented: $showNoBlocksAlert) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("Please create a spending block first to add expenses.")
            }
        }
    }
    
    private func closeMenu() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
            isExpanded = false
        }
    }
    
    private func deleteBlockWithToast(_ block: SpendingBlock) {
            // 1. Удаляем физически
            modelContext.delete(block)
            
            // 2. Показываем уведомление
            withAnimation(.spring()) {
                showDeleteToast = true
            }
            
            // 3. Прячем через 2 секунды
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                withAnimation {
                    showDeleteToast = false
                }
            }
        }
}

// MARK: - Переработанный FAB
private struct PlusMenuFAB: View {
    @Binding var isExpanded: Bool
    var onCreateBlock: () -> Void
    var onAddExpense: () -> Void
    
    private let size: CGFloat = 56
    private let spacing: CGFloat = 16

    var body: some View {
        ZStack(alignment: .bottom) {
            
            // Кнопка "Block"
            Button(action: onCreateBlock) {
                Circle()
                    .fill(.white.opacity(0))
                    .overlay(Image(systemName: "square.grid.2x2").foregroundColor(.white))
                    .frame(width: size, height: size)
            }
            .glassEffect(.clear.interactive())
            .offset(y: isExpanded ? -((size + spacing) * 2) : 0)
            .scaleEffect(isExpanded ? 1 : 0.3)
            .opacity(isExpanded ? 1 : 0)
            
            Button(action: onAddExpense) { // Вызываем действие
                Circle()
                    .fill(.white.opacity(0))
                    .overlay(Image(systemName: "creditcard").foregroundColor(.white))
                    .frame(width: size, height: size)
            }
            .glassEffect(.clear.interactive())
            .offset(y: isExpanded ? -(size + spacing) : 0)
            .scaleEffect(isExpanded ? 1 : 0.3)
            .opacity(isExpanded ? 1 : 0)

            // Основная кнопка Плюс
            Button {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                    isExpanded.toggle()
                }
            } label: {
                Circle()
                    .fill(.white.opacity(0))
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

    private func actionButton(systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Circle()
                .fill(.white.opacity(0))
                .overlay(
                    Image(systemName: systemName)
                        .font(.system(size: 18))
                        .foregroundColor(.white)
                )
                .frame(width: size, height: size)
        }
        .glassEffect(.clear.interactive())
        // Убираем лишние анимации внутри кнопки, за них отвечает родительский ZStack
    }
}

#Preview {
    MonoMainView()
}
