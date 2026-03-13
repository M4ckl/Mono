import SwiftUI
import SwiftData

struct SpendingCard: View {
    let block: SpendingBlock
    @Binding var isEditMode: Bool
    
    var onRemoveCompleted: () -> Void
    var onTapToEdit: () -> Void
    
    @AppStorage("appTheme") private var currentTheme: AppTheme = .mono
    @Environment(\.colorScheme) private var colorScheme

    @State private var showDeleteAlert = false
    @State private var jiggleRotation: Double = 0
    @State private var isPressing = false

    private var cardBackgroundColor: Color {
        colorScheme == .dark ? Color(white: 0.1) : Color.white
    }
    
    private var dividerColor: Color {
        colorScheme == .dark ? Color.white.opacity(0.2) : Color.black.opacity(0.1)
    }
    
    private var subtitleColor: Color {
        colorScheme == .dark ? .white.opacity(0.7) : .black.opacity(0.6)
    }
    
    var body: some View {
        cardContent
            .overlay(alignment: .topTrailing) {
                if isEditMode {
                    deleteBadge
                }
            }
            .scaleEffect(isPressing ? 1.04 : 1.0)
            .rotationEffect(.degrees(jiggleRotation))
            .onTapGesture(perform: handleTap)
            .onLongPressGesture(
                minimumDuration: 0.5,
                perform: handleLongPress,
                onPressingChanged: handlePressingChange
            )
            .alert("Delete Block?", isPresented: $showDeleteAlert) {
                Button("Cancel", role: .cancel) { }
                Button("Delete", role: .destructive) { onRemoveCompleted() }
            } message: {
                Text("Are you sure you want to delete '\(block.name)' and all its history?")
            }
            .onChange(of: isEditMode) { _, isEditing in
                updateJiggleAnimation(isEditing: isEditing)
            }
    }
}

// MARK: - UI Components
extension SpendingCard {
    
    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(block.todayAmount)")
                    .font(.system(size: 60, weight: .semibold))
                Text(block.currency)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundColor(.gray)
                Spacer()
            }
            .foregroundColor(.primary)
            .padding(.top, 16)
            .padding(.horizontal, 30)
            
            Divider()
                .background(dividerColor)
                .padding(.horizontal, 16)
                .padding(.vertical, 16)
            
            Text(block.name.uppercased())
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(subtitleColor)
                .tracking(2)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
                .padding(.bottom, 16)
        }
        .background(cardBackgroundColor)
        .cornerRadius(30)
        .shadow(color: colorScheme == .light ? Color.black.opacity(0.05) : .clear, radius: 10, y: 5)
    }
    
    private var deleteBadge: some View {
        Button(action: { showDeleteAlert = true }) {
            Image(systemName: "minus")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(colorScheme == .dark ? .black : .white)
                .frame(width: 32, height: 32)
                .background(colorScheme == .dark ? Color.white : Color.red)
                .clipShape(Circle())
                .shadow(color: .black.opacity(0.3), radius: 5, x: 0, y: 3)
        }
        .offset(x: 10, y: -10)
        .transition(.scale.combined(with: .opacity))
    }
}

// MARK: - Actions & Logic
extension SpendingCard {
    
    private func handleTap() {
        if !isEditMode {
            onTapToEdit()
        }
    }
    
    private func handleLongPress() {
        if !isEditMode {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) {
                isEditMode = true
            }
        }
    }
    
    private func handlePressingChange(isPressingNow: Bool) {
        if !isEditMode {
            withAnimation(.easeInOut(duration: 0.2)) {
                isPressing = isPressingNow
            }
        }
    }
    
    private func updateJiggleAnimation(isEditing: Bool) {
        if isEditing {
            isPressing = false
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

struct CreateBlockView: View {
    @Environment(\.dismiss) var dismiss
    @AppStorage("appTheme") private var currentTheme: AppTheme = .mono
    @Environment(\.colorScheme) private var colorScheme
    
    @State private var name = ""
    @State private var selectedCurrency = "USD"
    let currencies = ["USD", "EUR", "PLN"]

    @FocusState private var isNameFocused: Bool
    
    var onSave: (SpendingBlock) -> Void
    
    private var buttonTextColor: Color {
        if name.isEmpty { return .gray }
        return currentTheme == .mono ? (colorScheme == .dark ? .black : .white) : .white
    }
    
    private var buttonBgColor: Color {
        if name.isEmpty { return Color.secondary.opacity(0.2) }
        return currentTheme == .mono ? (colorScheme == .dark ? .white : .black) : currentTheme.accentColor
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color(uiColor: .systemBackground).ignoresSafeArea()
                
                VStack(spacing: 25) {
                    TextField("Block Name (e.g. Food)", text: $name)
                        .focused($isNameFocused)
                        .font(.system(size: 18, weight: .regular))
                        .padding()
                        .background(colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.05))
                        .cornerRadius(30)
                        .foregroundColor(.primary)
                    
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
                            let block = SpendingBlock(name: name, currency: selectedCurrency)
                            onSave(block)
                            dismiss()
                        }
                    } label: {
                        Text("Create")
                            .font(.headline)
                            .foregroundColor(buttonTextColor)
                            .frame(maxWidth: .infinity)
                            .frame(height: 55)
                            .background(buttonBgColor)
                            .cornerRadius(30)
                    }
                    .disabled(name.isEmpty)
                    .animation(.easeInOut(duration: 0.2), value: name.isEmpty)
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
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    isNameFocused = true
                }
            }
        }
    }
}
