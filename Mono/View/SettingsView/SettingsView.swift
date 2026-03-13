import SwiftUI
import StoreKit

struct SettingsView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) var colorScheme
    @AppStorage("appTheme") private var currentTheme: AppTheme = .mono
    @Environment(StoreManager.self) var storeManager
    
    @State private var showPaywall = false
    @State private var isThemeExpanded = false

    private var subscriptionPrice: String {
        if let product = storeManager.products.first {
            return product.displayPrice
        }
        return ""
    }

    private var premiumButtonTextColor: Color {
        currentTheme == .mono ? (colorScheme == .dark ? .black : .white) : .white
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                BackgroundView()
                    .ignoresSafeArea(.all)
                
                VStack(spacing: 0) {
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 16) {
                            themeSelectionSection
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 20)
                        .padding(.bottom, 100)
                    }
                    
                    Spacer()
                }
                bottomPremiumPanel
            }
            .toolbar { topToolbar }
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                Task { await storeManager.loadProducts() }
            }
        }
    }
}

// MARK: - UI Components
extension SettingsView {

    private var themeSelectionSection: some View {
        VStack(spacing: 0) {
            Button(action: toggleThemeMenu) {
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

    private var bottomPremiumPanel: some View {
        VStack {
            Spacer()
            VStack(spacing: 8) {
                if storeManager.isPremium {
                    NavigationLink(destination: ManagePayView()) {
                        HStack(spacing: 12) {
                            Text("Mono Plus Member")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                            Spacer()
                            Text("About")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(Color.primary.opacity(0.2)))
                        }
                        .foregroundColor(premiumButtonTextColor)
                        .padding(.horizontal, 20)
                        .frame(maxWidth: .infinity)
                        .frame(height: 62)
                        .background(currentTheme.accentColor)
                        .cornerRadius(30)
                        .shadow(color: currentTheme.accentColor.opacity(colorScheme == .light ? 0.3 : 0), radius: 15, x: 0, y: 8)
                    }
                } else {
                    NavigationLink(destination: PaywallView()) {
                        HStack(spacing: 12) {
                            Text("Upgrade to Mono Plus")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                            Spacer()

                            if !subscriptionPrice.isEmpty {
                                Text(subscriptionPrice)
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(Capsule().fill(Color.primary.opacity(0.2)))
                            } else {
                                ProgressView().tint(.white)
                            }
                        }
                        .foregroundColor(premiumButtonTextColor)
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
            .background(
                LinearGradient(
                    colors: [
                        (colorScheme == .dark ? Color.black : Color(hex: "F1F1F1")).opacity(0),
                        (colorScheme == .dark ? Color.black : Color(hex: "F1F1F1"))
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            )
        }
    }
    
    @ToolbarContentBuilder
    private var topToolbar: some ToolbarContent {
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
}

// MARK: - Logic
extension SettingsView {
    private func toggleThemeMenu() {
        if storeManager.isPremium {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                isThemeExpanded.toggle()
            }
        }
    }
}
