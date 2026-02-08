import SwiftUI
import SwiftData

struct SpendingCard: View {
    let block: SpendingBlock
    var onRemoveCompleted: () -> Void
    
    @State private var dragOffset: CGFloat = 0
    @State private var lastOffset: CGFloat = 0
    
    // Состояния анимации
    @State private var isReturning = false // Блокировка жестов
    @State private var isRed = false       // Стадия "Красный блок"
    @State private var isFading = false    // Стадия "Полное исчезновение"
    
    private let maxThreshold: CGFloat = -155

    var body: some View {
        if !isFading {
            ZStack(alignment: .trailing) {
                // MARK: - Кнопки действий (под карточкой)
                HStack(spacing: 12) {
                    actionButton(icon: "ellipsis.circle.fill", color: .gray, offset: dragOffset, trigger: -80) { }
                    actionButton(icon: "trash.fill", color: .red, offset: dragOffset, trigger: -30) {
                        startDeleteSequence()
                    }
                }
                .padding(.trailing, 25)
                .opacity(isRed ? 0 : 1) // Скрываем кнопки, когда блок краснеет

                // MARK: - Основная карточка
                ZStack {
                    // 1. Фон (меняет цвет)
                    RoundedRectangle(cornerRadius: 30)
                        .fill(isRed ? Color.red : Color(white: 0.1))
                    
                    // 2. Контент (Сумма, Текст) - исчезает при удалении
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text("\(block.todayAmount)")
                                .font(.system(size: 60, weight: .semibold))
                            Text(block.currency)
                                .font(.system(size: 20, weight: .medium))
                                .foregroundColor(.gray)
                            Spacer()
                        }
                        .foregroundColor(.white)
                        .padding(.top, 16)
                        .padding(.horizontal, 30)
                        
                        Divider()
                            .background(Color.white.opacity(0.2))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 16)
                        
                        Text(block.name.uppercased())
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.white.opacity(0.7))
                            .tracking(2)
                            .frame(maxWidth: .infinity)
                            .multilineTextAlignment(.center)
                            .padding(.bottom, 16)
                    }
                    .opacity(isRed ? 0 : 1) // <--- ВОТ ТУТ ГЛАВНОЕ ИЗМЕНЕНИЕ
                    
                    // 3. Иконка корзины (Появляется только на красном фоне)
                    if isRed {
                        Image(systemName: "trash.fill")
                            .font(.system(size: 40))
                            .foregroundColor(.white)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .offset(x: dragOffset)
                .gesture(isReturning ? nil : // Блокируем свайп во время анимации
                    DragGesture()
                        .onChanged { value in
                            let newTranslation = lastOffset + value.translation.width
                            dragOffset = newTranslation < 0 ? newTranslation : newTranslation * 0.2
                        }
                        .onEnded { value in
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                if dragOffset < -70 {
                                    dragOffset = maxThreshold
                                } else {
                                    dragOffset = 0
                                }
                                lastOffset = dragOffset
                            }
                        }
                )
            }
            .transition(.opacity)
        }
    }
    
    // MARK: - Логика анимации
    private func startDeleteSequence() {
        // 1. Возвращаем свайп на место
        isReturning = true
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            dragOffset = 0
        }
        
        // 2. Превращаем в красный блок (контент исчезает, корзина появляется)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            withAnimation(.easeInOut(duration: 0.3)) {
                isRed = true
            }
        }
        
        // 3. Растворяем весь блок
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            withAnimation(.easeOut(duration: 0.4)) {
                isFading = true
            }
        }
        
        // 4. Удаляем данные и показываем Toast
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
            onRemoveCompleted()
        }
    }
    
    private func actionButton(icon: String, color: Color, offset: CGFloat, trigger: CGFloat, action: @escaping () -> Void) -> some View {
        let growthDuration: CGFloat = 40
        let progress = min(max((offset - trigger) / -growthDuration, 0), 1)
        
        return Button(action: action) {
            Circle()
                .fill(color)
                .frame(width: 50, height: 50)
                .overlay(Image(systemName: icon).font(.system(size: 18)).foregroundColor(.white))
        }
        .scaleEffect(progress)
        .opacity(progress)
    }
}

struct CreateBlockView: View {
    @Environment(\.dismiss) var dismiss
    @State private var name = ""
    @State private var selectedCurrency = "USD"
    let currencies = ["USD", "EUR", "PLN"]
    
    var onSave: (SpendingBlock) -> Void
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(white: 0.05).ignoresSafeArea()
                
                VStack(spacing: 25) {
                    TextField("Block Name (e.g. Food)", text: $name)
                        .font(.system(size: 18, weight: .regular))
                        .padding()
                        .background(Color.white.opacity(0.05))
                        .cornerRadius(30)
                        .foregroundColor(.white)
                    
                    Picker("Currency", selection: $selectedCurrency) {
                        ForEach(currencies, id: \.self) { curr in
                            Text(curr).tag(curr)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)
                    Spacer()
                    Button {
                        if !name.isEmpty {
                            // Создаем объект здесь
                            let block = SpendingBlock(name: name, currency: selectedCurrency)
                            // Передаем его в onSave
                            onSave(block)
                            dismiss()
                        }
                    } label: {
                        Text("Create")
                            .font(.headline)
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .frame(height: 55)
                            .background(Color.white)
                            .cornerRadius(30)
                    }
                }
                .padding(20)
            }
            .navigationTitle("New Block")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }.foregroundColor(.gray)
                }
            }
        }
    }
}
