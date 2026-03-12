import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct MonoMainView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(StoreManager.self) private var storeManager
    @Query(sort: \SpendingBlock.order) private var blocks: [SpendingBlock]
    @AppStorage("appTheme") private var currentTheme: AppTheme = .mono
    @Environment(\.colorScheme) private var colorScheme
    @State private var localBlocks: [SpendingBlock] = []
    
    @State private var isExpanded = false
    @State private var showCreateBlock = false
    @State private var showAddExpense = false
    @State private var showNoBlocksAlert = false
    @State private var showTrends = false
    @State private var showDeleteToast = false
    @State private var showDebugger = false
    
    @State private var isEditMode = false
    @State private var blockToEdit: SpendingBlock? = nil
    @State private var showDeleteAllAlert = false
    @State private var showSettings = false
    
    @State private var draggingID: UUID? = nil
    @State private var dragOffset: CGFloat = 0
    @State private var draggedOriginalIndex: Int? = nil
    @State private var draggedCurrentIndex: Int? = nil
    
    private let cardStride: CGFloat = 160
    
    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                BackgroundView()
                
                VStack(spacing: 20) {
                    ForEach(localBlocks) { block in
                        SpendingCard(
                            block: block,
                            isEditMode: $isEditMode,
                            onRemoveCompleted: { deleteBlockWithToast(block) },
                            onTapToEdit: { blockToEdit = block }
                        )
                        .scaleEffect(draggingID == block.id ? 1.05 : 1.0)
                        .shadow(color: draggingID == block.id ? .black.opacity(0.4) : .clear, radius: 15, y: 10)
                        .zIndex(draggingID == block.id ? 100 : 0)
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
                                    
                                    withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                                        if orig != newIdx {
                                            let movedItem = localBlocks.remove(at: orig)
                                            localBlocks.insert(movedItem, at: newIdx)
                                        }
                                        draggingID = nil
                                        dragOffset = 0
                                        draggedOriginalIndex = nil
                                        draggedCurrentIndex = nil
                                    }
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
                .padding(.top, isEditMode ? 15 : 20)
                .padding(.horizontal, 20)
                .animation(.spring(response: 0.5, dampingFraction: 0.8), value: isEditMode)
                
                if !isEditMode {
                    if isExpanded {
                        Color.black.opacity(0.4)
                            .ignoresSafeArea()
                            .onTapGesture { closeMenu() }
                            .zIndex(1)
                            .transition(.opacity)
                    }
                    
                    HStack {
                        Button(action: { showTrends = true }) {
                            Image(systemName: "chart.line.uptrend.xyaxis")
                                .font(.system(size: 20)).frame(width: 56, height: 56).foregroundStyle(currentTheme.accentColor)
                        }
                        .glassEffect(.clear.interactive())
                        .fullScreenCover(isPresented: $showTrends) { TrendsView() }
                        
                        Spacer()
                        
                        PlusMenuFAB(
                            isExpanded: $isExpanded,
                            hasBlocks: !localBlocks.isEmpty,
                            canCreateMore: storeManager.isPremium ? localBlocks.count < 3 : localBlocks.count < 1,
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
                    .padding(.horizontal, 25)
                    .padding(.bottom, 10)
                    .zIndex(2)
                    .transition(.move(edge: .bottom)
                        .combined(with: .opacity))
                }
                
                if showDeleteToast {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                        
                        Text("Deleted")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.primary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(
                        Capsule()
                            .fill(colorScheme == .dark ? Color(white: 0.15) : Color.white)
                    )
                    .shadow(color: Color.black.opacity(colorScheme == .light ? 0.1 : 0), radius: 10, x: 0, y: 5)
                    .padding(.bottom, isEditMode ? 40 : 100)
                    .zIndex(100)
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
                        Text("").font(.system(size: 16, weight: .bold)).tracking(2).foregroundColor(.primary)
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(action: { withAnimation { isEditMode = false } }) {
                            Text("Done").foregroundColor(.primary).font(.system(size: 16, weight: .bold))
                        }
                    }
                    
                } else if isExpanded {
                    ToolbarItem(placement: .principal) {
                        VStack(spacing: 2) {
                            Text("TODAY").font(.system(size: 16, weight: .bold)).tracking(2)
                            Text(Date().formatted(.dateTime.day().month().year())).font(.system(size: 12))
                        }
                        .opacity(0)
                    }
                    
                    
                } else {
                    ToolbarItem(placement: .principal) {
                        VStack(spacing: 2) {
                            Text("TODAY").font(.system(size: 16, weight: .bold)).tracking(2).foregroundColor(.primary)
                            Text(Date().formatted(.dateTime.day().month().year())).font(.system(size: 12)).foregroundColor(.gray)
                        }
                    }
                    
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(action: { showSettings = true }) {
                            Image(systemName: "gear")
                                .font(.system(size: 20, weight: .light))
                                .foregroundColor(currentTheme.accentColor)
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
        .onAppear {
            localBlocks = blocks
        }
        .onChange(of: blocks) { _, newBlocks in
            if draggingID == nil && !isEditMode {
                localBlocks = newBlocks
            }
        }
    }
    
    func visualOffset(for block: SpendingBlock) -> CGFloat {
        if draggingID == block.id {
            return dragOffset
        }
        guard let _ = draggingID,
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
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            if let index = localBlocks.firstIndex(of: block) {
                localBlocks.remove(at: index)
            }
        }
        
        modelContext.delete(block)
        
        withAnimation(.spring()) { showDeleteToast = true }
        
        if localBlocks.isEmpty {
            withAnimation { isEditMode = false }
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            withAnimation { showDeleteToast = false }
        }
    }
    
    private func deleteAllBlocks() {
        
        for block in localBlocks {
            modelContext.delete(block)
        }
        
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            localBlocks.removeAll()
            isEditMode = false
        }
    }
}

private struct PlusMenuFAB: View {
    @Binding var isExpanded: Bool
    var hasBlocks: Bool
    var canCreateMore: Bool
    var onCreateBlock: () -> Void
    var onAddExpense: () -> Void
    @AppStorage("appTheme") private var currentTheme: AppTheme = .mono
    @Environment(\.colorScheme) private var colorScheme
    
    private let size: CGFloat = 56
    
    private var fabBgColor: Color {
        colorScheme == .dark ? Color(white: 0.15) : Color.white
    }
    
    var body: some View {
        ZStack(alignment: .bottom) {
            if canCreateMore {
                Button(action: onCreateBlock) {
                    Circle().fill(fabBgColor)
                        .overlay(Image(systemName: "square.grid.2x2").foregroundColor(currentTheme.accentColor))
                        .frame(width: size, height: size)
                }
                .glassEffect(.clear.interactive())
                .offset(y: isExpanded ? -((size + 16) * 2) : 0)
                .scaleEffect(isExpanded ? 1 : 0.3)
                .opacity(isExpanded ? 1 : 0)
            }
            
            Button(action: onAddExpense) {
                Circle().fill(fabBgColor)
                    .overlay(Image(systemName: "creditcard")
                        .foregroundColor(hasBlocks ? currentTheme.accentColor : .gray))
                    .frame(width: size, height: size)
            }
            .glassEffect(.clear.interactive())
            .offset(y: isExpanded ? -(size + 16) : 0)
            .scaleEffect(isExpanded ? 1 : 0.3)
            .opacity(isExpanded ? 1 : 0)
            .disabled(!hasBlocks)
            
            Button {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { isExpanded.toggle() }
            } label: {
                Circle().fill(fabBgColor)
                    .overlay(
                        Image(systemName: "plus")
                            .font(.system(size: 22))
                            .rotationEffect(.degrees(isExpanded ? 45 : 0))
                            .foregroundColor(currentTheme.accentColor)
                    )
                    .frame(width: size, height: size)
            }
            .glassEffect(.clear.interactive())
        }
    }
}
