import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) var dismiss
    
    // Состояния настроек
    @State private var isPrivacyEnabled = false
    @State private var isThemeExpanded = false
    @State private var selectedThemeIndex = 0
    
    // Доступные темы (0 - без темы/по умолчанию, остальные - цветные)
    let themes: [(name: String, color: Color)] = [
        ("Mono", .white),       // 0: Без темы (базовая белая)
        ("Ocean", .blue),       // 1
        ("Forest", .green),     // 2
        ("Sunset", .orange),    // 3
        ("Berry", .pink),       // 4
        ("Midnight", .indigo)   // 5
    ]
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                
                VStack(spacing: 20) {
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 16) {
                            
                            // MARK: - PRIVACY BLOCK
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("PRIVACY MODE")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundColor(.white)
                                        .tracking(1)
                                    Text("Hide amounts when app is inactive")
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundColor(.gray)
                                }
                                Spacer()
                                Toggle("", isOn: $isPrivacyEnabled)
                                    .labelsHidden()
                                    .tint(.white) // Белый свитчер в стиле Mono
                            }
                            .padding(20)
                            .background(Color(white: 0.1))
                            .cornerRadius(20)
                            
                            // MARK: - THEME SELECTOR BLOCK
                            VStack(spacing: 0) {
                                Button(action: {
                                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                                        isThemeExpanded.toggle()
                                    }
                                }) {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text("APP THEME")
                                                .font(.system(size: 14, weight: .bold))
                                                .foregroundColor(.white)
                                                .tracking(1)
                                            Text(themes[selectedThemeIndex].name)
                                                .font(.system(size: 10, weight: .medium))
                                                .foregroundColor(.gray)
                                        }
                                        Spacer()
                                        
                                        // Кружок текущей темы
                                        Circle()
                                            .fill(themes[selectedThemeIndex].color)
                                            .frame(width: 16, height: 16)
                                        
                                        Image(systemName: "chevron.down")
                                            .foregroundColor(.gray)
                                            .font(.system(size: 14, weight: .bold))
                                            .rotationEffect(.degrees(isThemeExpanded ? -180 : 0))
                                    }
                                    .padding(20)
                                    .background(Color(white: 0.1))
                                }
                                
                                // Развернутая палитра тем
                                if isThemeExpanded {
                                    VStack(spacing: 15) {
                                        Divider().background(Color.white.opacity(0.1))
                                        
                                        HStack(spacing: 15) {
                                            ForEach(0..<themes.count, id: \.self) { index in
                                                ThemeCircle(
                                                    themeColor: themes[index].color,
                                                    isSelected: selectedThemeIndex == index,
                                                    onTap: {
                                                        withAnimation(.spring()) {
                                                            selectedThemeIndex = index
                                                        }
                                                    }
                                                )
                                            }
                                        }
                                        .padding(.horizontal, 20)
                                        .padding(.bottom, 20)
                                    }
                                    .background(Color(white: 0.1))
                                }
                            }
                            .cornerRadius(20)
                            .clipped()
                            
                            // Заглушка для будущих настроек
                            HStack {
                                Text("DATA EXPORT")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.white)
                                    .tracking(1)
                                Spacer()
                                Image(systemName: "square.and.arrow.up")
                                    .foregroundColor(.gray)
                            }
                            .padding(20)
                            .background(Color(white: 0.1))
                            .cornerRadius(20)
                            
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 20)
                    }
                    
                    // MARK: - SUBSCRIPTION BUTTON
                    VStack(spacing: 8) {
                        Button(action: {
                            // Логика покупки
                        }) {
                            HStack {
                                Image(systemName: "star.fill")
                                    .foregroundColor(.black)
                                Text("Upgrade to Mono+")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(.black)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 60)
                            .background(Color.white)
                            .cornerRadius(30)
                        }
                        
                        Text("$0.99 / month. Cancel anytime.")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.gray)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 30) // Отступ от нижнего края экрана
                }
            }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("SETTINGS")
                        .font(.system(size: 16, weight: .bold))
                        .tracking(2)
                        .foregroundColor(.white)
                }
                
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: { dismiss() }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(.white)
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(Color(white: 0.15)))
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

// MARK: - Компонент кружочка для выбора темы
struct ThemeCircle: View {
    let themeColor: Color
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            Circle()
                .fill(themeColor)
                .frame(width: 36, height: 36)
                // Если цвет базовый (белый), делаем его менее ярким, чтобы не бил по глазам
                .opacity(themeColor == .white ? 0.8 : 1.0)
                .overlay(
                    Circle()
                        .stroke(isSelected ? Color.white : Color.clear, lineWidth: 3)
                        .scaleEffect(1.2) // Кольцо выбора чуть больше самого кружка
                )
                .animation(.spring(), value: isSelected)
        }
    }
}
