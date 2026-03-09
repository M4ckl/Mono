import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) var colorScheme
    @AppStorage("appTheme") private var currentTheme: AppTheme = .mono
    
    @State private var isThemeExpanded = false
    
    var body: some View {
        NavigationStack {
            ZStack {
                BackgroundView()
                    .ignoresSafeArea(.all)
                
                VStack(spacing: 20) {
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 16) {
                            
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
                                                .foregroundColor(.primary)
                                                .tracking(1)
                                            
                                            Text(currentTheme.rawValue)
                                                .font(.system(size: 10, weight: .medium))
                                                .foregroundColor(.secondary)
                                        }
                                        Spacer()
                                        
                                        Circle()
                                            .fill(currentTheme.accentColor)
                                            .frame(width: 16, height: 16)
                                        
                                        Image(systemName: "chevron.down")
                                            .foregroundColor(.secondary)
                                            .font(.system(size: 14, weight: .bold))
                                            .rotationEffect(.degrees(isThemeExpanded ? -180 : 0))
                                    }
                                    .padding(20)
                                    .background(colorScheme == .dark ? Color(white: 0.1) : Color.white)
                                }
                                
                                if isThemeExpanded {
                                    VStack(spacing: 15) {
                                        Divider()
                                            .background(Color.primary.opacity(0.1))
                                        
                                        HStack(spacing: 15) {
                                            ForEach(AppTheme.allCases, id: \.self) { theme in
                                                ThemeCircle(
                                                    themeColor: theme.accentColor,
                                                    isSelected: currentTheme == theme,
                                                    onTap: {
                                                        withAnimation(.spring()) {
                                                            currentTheme = theme
                                                        }
                                                    }
                                                )
                                            }
                                        }
                                        .padding(.horizontal, 20)
                                        .padding(.bottom, 20)
                                    }
                                    .background(colorScheme == .dark ? Color(white: 0.1) : Color.white)
                                }
                            }
                            .cornerRadius(20)
                            .clipped()
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 20)
                    }
                    
                    VStack(spacing: 8) {
                        Button(action: {
                        }) {
                            HStack {
                                Image(systemName: "star.fill")
                                Text("Upgrade to Mono+")
                                    .font(.system(size: 16, weight: .bold))
                            }
                            .foregroundColor(currentTheme == .mono && colorScheme == .light ? .white : (currentTheme == .mono ? .black : .white))
                            .frame(maxWidth: .infinity)
                            .frame(height: 60)
                            .background(currentTheme.accentColor)
                            .cornerRadius(30)
                        }
                        
                        Text("$0.99 / month. Cancel anytime.")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 30)
                }
            }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("SETTINGS")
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
}

struct ThemeCircle: View {
    let themeColor: Color
    let isSelected: Bool
    let onTap: () -> Void
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        Button(action: onTap) {
            ZStack {
                Circle()
                    .fill(themeColor)
                    .frame(width: 36, height: 36)
                    .overlay(
                        Circle()
                            .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                    )
                
                if isSelected {
                    Circle()
                        .stroke(themeColor, lineWidth: 3)
                        .frame(width: 46, height: 46)
                }
            }
        }
        .animation(.spring(response: 0.3), value: isSelected)
    }
}
