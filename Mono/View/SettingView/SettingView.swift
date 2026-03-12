import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) var colorScheme
    @AppStorage("appTheme") private var currentTheme: AppTheme = .mono
    @Environment(StoreManager.self) var storeManager
    @State private var showPaywall = false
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
                                    if storeManager.isPremium {
                                        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                                            isThemeExpanded.toggle()
                                        }
                                    }
                                }) {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text("APP THEME")
                                                .font(.system(size: 14, weight: .bold))
                                                .foregroundColor(.primary)
                                                .tracking(1)
                                            
                                            Text(storeManager.isPremium ? currentTheme.rawValue : "Mono")
                                                .font(.system(size: 10, weight: .medium))
                                                .foregroundColor(.secondary)
                                        }
                                        Spacer()
                                        
                                        Circle()
                                            .fill(currentTheme.accentColor)
                                            .frame(width: 16, height: 16)

                                        if storeManager.isPremium {
                                            Image(systemName: "chevron.down")
                                                .foregroundColor(.secondary)
                                                .font(.system(size: 14, weight: .bold))
                                                .rotationEffect(.degrees(isThemeExpanded ? -180 : 0))
                                        }
                                    }
                                    .padding(20)
                                    .background(colorScheme == .dark ? Color(white: 0.1) : Color.white)
                                }
                                
                                if isThemeExpanded && storeManager.isPremium {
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
                            .cornerRadius(30)
                            .clipped()
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 20)
                    }
                    
                    VStack(spacing: 8) {
                        if storeManager.isPremium {
                            NavigationLink(destination: ManagePayView().navigationBarBackButtonHidden(true)) {
                                HStack(spacing: 12) {
                                    Text("Mono Plus Member")
                                        .font(.system(size: 16, weight: .bold, design: .rounded))
                                    
                                    Spacer()
                                    
                                    Text("About")
                                        .font(.system(size: 14, weight: .bold, design: .rounded))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(
                                            Capsule()
                                                .fill(colorScheme == .dark ? Color.black.opacity(0.2) : Color.white.opacity(0.2))
                                        )
                                }
                                .foregroundColor(currentTheme == .mono ? (colorScheme == .dark ? .black : .white) : .white)
                                .padding(.horizontal, 20)
                                .frame(maxWidth: .infinity)
                                .frame(height: 62)
                                .background(currentTheme.accentColor)
                                .cornerRadius(30)
                                .shadow(color: currentTheme.accentColor.opacity(colorScheme == .light ? 0.3 : 0), radius: 15, x: 0, y: 8)
                            }
                        } else {
                            NavigationLink(destination: PaywallView().navigationBarBackButtonHidden(true)) {
                                HStack(spacing: 12) {
                                    Text("Upgrade to Mono Plus")
                                        .font(.system(size: 16, weight: .bold, design: .rounded))
                                    
                                    Spacer()
                                    
                                    Text("$0.99")
                                        .font(.system(size: 16, weight: .bold, design: .rounded))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(
                                            Capsule()
                                                .fill(colorScheme == .dark ? Color.black.opacity(0.2) : Color.white.opacity(0.2))
                                        )
                                }
                                .foregroundColor(currentTheme == .mono ? (colorScheme == .dark ? .black : .white) : .white)
                                .padding(.horizontal, 20)
                                .frame(maxWidth: .infinity)
                                .frame(height: 62)
                                .background(currentTheme.accentColor)
                                .cornerRadius(30)
                                .shadow(color: currentTheme.accentColor.opacity(colorScheme == .light ? 0.3 : 0), radius: 15, x: 0, y: 8)
                            }
                        }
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
