import SwiftUI
import SwiftData
import UniformTypeIdentifiers // Нужно для Drag & Drop

struct MonoMainView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \SpendingBlock.order) private var blocks: [SpendingBlock]
    
    // ЛОКАЛЬНЫЙ МАССИВ: Нужен для мгновенной анимации без "прыжков" базы данных
    @State private var localBlocks: [SpendingBlock] = []
    
    @State private var isExpanded = false
    @State private var showCreateBlock = false
    @State private var showAddExpense = false
    @State private var showNoBlocksAlert = false
    @State private var showTrends = false
    @State private var showDeleteToast = false
    @State private var showDebugger = false
    
    // MARK: - РЕЖИМ РЕДАКТИРОВАНИЯ
    @State private var isEditMode = false
    @State private var blockToEdit: SpendingBlock? = nil
    @State private var showDeleteAllAlert = false
    @State private var showSettings = false
    
    // MARK: - ФИЗИКА DRAG & DROP
    @State private var draggingID: UUID? = nil
    @State private var dragOffset: CGFloat = 0
    @State private var draggedOriginalIndex: Int? = nil
    @State private var draggedCurrentIndex: Int? = nil
    
    private let cardStride: CGFloat = 160 // Физическая высота карточки + отступ

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                Color.black.ignoresSafeArea()
                
                // MARK: - СПИСОК БЛОКОВ
                VStack(spacing: 20) {
                    ForEach(localBlocks) { block in
                        SpendingCard(
                            block: block,
                            isEditMode: $isEditMode,
                            onRemoveCompleted: { deleteBlockWithToast(block) },
                            onTapToEdit: { blockToEdit = block }
                        )
                        // Эффекты для блока, который мы сейчас тянем
                        .scaleEffect(draggingID == block.id ? 1.05 : 1.0)
                        .shadow(color: draggingID == block.id ? .black.opacity(0.4) : .clear, radius: 15, y: 10)
                        .zIndex(draggingID == block.id ? 100 : 0)
                        // Смещение для анимации
                        .offset(y: visualOffset(for: block))
                        .simultaneousGesture(
                            isEditMode ? DragGesture()
                                .onChanged { value in
                                    if draggingID == nil {
                                        draggingID = block.id
                                        draggedOriginalIndex = localBlocks.firstIndex(of: block)
                                        draggedCurrentIndex = draggedOriginalIndex
                                        let generator = UIImpactFeedbackGenerator(style: .light)
                                        generator.impactOccurred()
                                    }
                                    
                                    dragOffset = value.translation.height
                                    
                                    guard let orig = draggedOriginalIndex else { return }
                                    let shifts = Int(round(dragOffset / cardStride))
                                    var newIndex = orig + shifts
                                    newIndex = max(0, min(localBlocks.count - 1, newIndex))
                                    
                                    // Плавное раздвижение других карточек
                                    if draggedCurrentIndex != newIndex {
                                        let generator = UIImpactFeedbackGenerator(style: .rigid)
                                        generator.impactOccurred()
                                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                            draggedCurrentIndex = newIndex
                                        }
                                    }
                                }
                                .onEnded { _ in
                                    guard let orig = draggedOriginalIndex, let newIdx = draggedCurrentIndex else { return }
                                    
                                    // 1. Идеально плавно меняем блоки местами в UI
                                    withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                                        if orig != newIdx {
                                            let movedItem = localBlocks.remove(at: orig)
                                            localBlocks.insert(movedItem, at: newIdx)
                                        }
                                        
                                        // Сброс смещений ДОЛЖЕН БЫТЬ В ТОЙ ЖЕ АНИМАЦИИ
                                        draggingID = nil
                                        dragOffset = 0
                                        draggedOriginalIndex = nil
                                        draggedCurrentIndex = nil
                                    }
                                    
                                    // 2. Тихо сохраняем новый порядок в базу данных в фоне
                                    if orig != newIdx {
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                            for (index, b) in localBlocks.enumerated() {
                                                b.order = index
                                            }
                                        }
                                    }
                                }
                            : nil
                        )
                    }
                    Spacer()
                }
                // Плавный сдвиг всего списка повыше при входе в режим редактирования
                .padding(.top, isEditMode ? -20 : 0)
                .padding(.horizontal, 20)
                .animation(.spring(response: 0.5, dampingFraction: 0.8), value: isEditMode)
                
                // MARK: - НИЖНЕЕ МЕНЮ
                if !isEditMode {
                    if isExpanded {
                        Color.black.opacity(0.4).ignoresSafeArea().onTapGesture { closeMenu() }
                    }
                    
                    HStack {
                        Button(action: { showTrends = true }) {
                            Image(systemName: "chart.line.uptrend.xyaxis")
                                .font(.system(size: 20)).frame(width: 56, height: 56).foregroundStyle(.white)
                        }
                        .glassEffect(.clear.interactive())
                        .fullScreenCover(isPresented: $showTrends) { TrendsView() }
                        
                        Spacer()
                        
                        PlusMenuFAB(
                            isExpanded: $isExpanded,
                            hasBlocks: !localBlocks.isEmpty,
                            canCreateMore: localBlocks.count < 3,
                            onCreateBlock: {
                                isExpanded = false; showCreateBlock = true
                            },
                            onAddExpense: {
                                if localBlocks.isEmpty {
                                    isExpanded = false; showNoBlocksAlert = true
                                } else {
                                    isExpanded = false; showAddExpense = true
                                }
                            }
                        )
                    }
                    .padding(.horizontal, 25).padding(.bottom, 10)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                
                if showDeleteToast {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill").foregroundColor(.green)
                        Text("Deleted").font(.system(size: 14, weight: .medium)).foregroundColor(.white)
                    }
                    .padding(.horizontal, 16).padding(.vertical, 12).background(Capsule().fill(Color(white: 0.15)))
                    .padding(.bottom, isEditMode ? 40 : 100).zIndex(100)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .toolbar {
                if isEditMode {
                    ToolbarItem(placement: .topBarLeading) {
                        Button(action: { showDeleteAllAlert = true }) {
                            Text("Delete All").foregroundColor(.red).font(.system(size: 16, weight: .semibold))
                        }
                    }
                    ToolbarItem(placement: .principal) {
                        Text("").font(.system(size: 16, weight: .bold)).tracking(2).foregroundColor(.white)
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(action: { withAnimation { isEditMode = false } }) {
                            Text("Done").foregroundColor(.white).font(.system(size: 16, weight: .bold))
                        }
                    }
                } else {
                    ToolbarItem(placement: .principal) {
                        VStack(spacing: 2) {
                            Text("TODAY").font(.system(size: 16, weight: .bold)).tracking(2).foregroundColor(.white)
                            Text(Date().formatted(.dateTime.day().month().year())).font(.system(size: 12)).foregroundColor(.gray)
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(action: { showSettings = true }) {
                            Image(systemName: "gear")
                                .font(.system(size: 20, weight: .light))
                                .foregroundColor(.white)
                        }
                    }
                }
            }
            .alert("Delete All Blocks?", isPresented: $showDeleteAllAlert) {
                Button("Cancel", role: .cancel) { }
                Button("Delete All", role: .destructive) { deleteAllBlocks() }
            } message: { Text("This will delete all blocks and their history permanently.") }
                .fullScreenCover(item: $blockToEdit) { block in
                    EditBlockView(block: block)
                }
                .fullScreenCover(isPresented: $showSettings) {
                    SettingsView()
                }
            .sheet(isPresented: $showDebugger) { DebugView().presentationDetents([.large]) }
            .sheet(isPresented: $showCreateBlock) {
                CreateBlockView { newBlock in
                    newBlock.order = localBlocks.count
                    modelContext.insert(newBlock)
                }
                .presentationDetents([.fraction(0.5)]).presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showAddExpense) {
                AddExpenseView().presentationDetents([.fraction(0.6)]).presentationDragIndicator(.visible)
            }
        }
        // СИНХРОНИЗАЦИЯ БАЗЫ ДАННЫХ И ЛОКАЛЬНОГО МАССИВА
        .onAppear {
            localBlocks = blocks
        }
        .onChange(of: blocks) { _, newBlocks in
            // Обновляем только если мы ничего не тащим, чтобы не сбить анимацию
            if draggingID == nil && !isEditMode {
                localBlocks = newBlocks
            }
        }
    }
    
    // ВЫЧИСЛЕНИЕ СМЕЩЕНИЙ
    func visualOffset(for block: SpendingBlock) -> CGFloat {
        if draggingID == block.id {
            return dragOffset
        }
        guard let dragID = draggingID,
        let orig = draggedOriginalIndex,
        let curr = draggedCurrentIndex,
        let myIdx = localBlocks.firstIndex(of: block) else { return 0 }
        
        if orig < curr {
            if myIdx > orig && myIdx <= curr { return -cardStride }
        } else if orig > curr {
            if myIdx < orig && myIdx >= curr { return cardStride }
        }
        return 0
    }
    
    private func closeMenu() { withAnimation(.spring()) { isExpanded = false } }
    
    private func deleteBlockWithToast(_ block: SpendingBlock) {
            // 1. ПЛАВНО удаляем блок из локального массива (чтобы он исчез с экрана)
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                if let index = localBlocks.firstIndex(of: block) {
                    localBlocks.remove(at: index)
                }
            }
            
            // 2. Удаляем блок из базы данных (SwiftData)
            modelContext.delete(block)
            
            // 3. Показываем плашку "Удалено"
            withAnimation(.spring()) { showDeleteToast = true }
            
            // 4. Если блоков больше не осталось, выключаем режим тряски
            if localBlocks.isEmpty {
                withAnimation { isEditMode = false }
            }
            
            // 5. Прячем плашку
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                withAnimation { showDeleteToast = false }
            }
        }
        
        private func deleteAllBlocks() {
            // Удаляем всё из базы данных
            for block in localBlocks {
                modelContext.delete(block)
            }
            
            // ПЛАВНО очищаем экран и выходим из режима редактирования
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                localBlocks.removeAll()
                isEditMode = false
            }
        }
}

// MARK: - ЛОГИКА ПЕРЕТАСКИВАНИЯ (Drag & Drop)
struct ReorderDelegate: DropDelegate {
    let item: SpendingBlock
    let items: [SpendingBlock]
    @Binding var draggedItem: SpendingBlock?

    func dropEntered(info: DropInfo) {
        guard let draggedItem = self.draggedItem else { return }
        guard draggedItem != item else { return }
        
        // Находим индексы
        guard let fromIndex = items.firstIndex(of: draggedItem),
              let toIndex = items.firstIndex(of: item) else { return }
        
        // Магия сортировки: мы меняем значения .order у элементов,
        // и SwiftData (благодаря @Query) автоматически перерисует экран
        withAnimation(.spring()) {
            // Временный массив для перерасчета
            var updatedItems = items
            let movedItem = updatedItems.remove(at: fromIndex)
            updatedItems.insert(movedItem, at: toIndex)
            
            // Переназначаем всем order по их новой позиции в массиве
            for (index, block) in updatedItems.enumerated() {
                block.order = index
            }
        }
    }

    func performDrop(info: DropInfo) -> Bool {
        self.draggedItem = nil
        return true
    }
    
    func dropUpdated(info: DropInfo) -> DropProposal? {
        return DropProposal(operation: .move)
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
