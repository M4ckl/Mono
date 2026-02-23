import SwiftUI
import SwiftData

struct SpendingCard: View {
    let block: SpendingBlock
    @Binding var isEditMode: Bool
    var onRemoveCompleted: () -> Void
    var onTapToEdit: () -> Void
    
    @State private var showDeleteAlert = false
    @State private var jiggleRotation: Double = 0
    @State private var isPressing = false // Отслеживает, держит ли пользователь палец
    
    var body: some View {
        ZStack(alignment: .topTrailing) {
            
            // ОСНОВНАЯ КАРТОЧКА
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
            .background(Color(white: 0.1))
            .cornerRadius(30)
            
            // КРЕСТИК УДАЛЕНИЯ
            if isEditMode {
                Button(action: { showDeleteAlert = true }) {
                    Image(systemName: "minus")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.black)
                        .frame(width: 32, height: 32)
                        .background(Color.white)
                        .clipShape(Circle())
                        .shadow(color: .black.opacity(0.5), radius: 5, x: 0, y: 3)
                }
                .offset(x: 10, y: -10)
                .transition(.scale.combined(with: .opacity))
            }
        }
        // Эффект увеличения при зажатии
        .scaleEffect(isPressing ? 1.04 : 1.0)
        // Эффект тряски
        .rotationEffect(.degrees(jiggleRotation))
        // Обычный клик
        .onTapGesture {
            if !isEditMode { onTapToEdit() }
        }
        // Жест долгого нажатия с отслеживанием фазы
        .onLongPressGesture(minimumDuration: 0.5, perform: {
            if !isEditMode {
                let generator = UIImpactFeedbackGenerator(style: .medium)
                generator.impactOccurred()
                // Плавный переход в режим редактирования
                withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) {
                    isEditMode = true
                }
            }
        }) { pressing in
            // Эта часть вызывается, как только палец коснулся экрана
            if !isEditMode {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isPressing = pressing
                }
            }
        }
        .alert("Delete Block?", isPresented: $showDeleteAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) { onRemoveCompleted() }
        } message: { Text("Are you sure you want to delete '\(block.name)' and all its history?") }
        .onChange(of: isEditMode) { _, isEditing in
            if isEditing {
                isPressing = false // Сбрасываем увеличение, когда включился режим
                DispatchQueue.main.asyncAfter(deadline: .now() + Double.random(in: 0...0.05)) {
                    withAnimation(Animation.linear(duration: 0.13).repeatForever(autoreverses: true)) {
                        jiggleRotation = 1.5
                    }
                }
            } else {
                withAnimation(.spring()) {
                    jiggleRotation = 0
                }
            }
        }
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
