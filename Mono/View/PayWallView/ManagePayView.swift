import SwiftUI
import StoreKit

struct ManagePayView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) var colorScheme
    @Environment(StoreManager.self) var storeManager
    @AppStorage("appTheme") private var currentTheme: AppTheme = .mono
    
    @State private var appearanceOpacity: Double = 0

    private let unlockedFeatures: [(icon: String, title: String)] = [
        ("square.grid.2x2.fill", "Up to 3 Spending Blocks"),
        ("sparkles", "Smart Analytics"),
        ("paintpalette.fill", "5 Exclusive Themes"),
        ("calendar.day.timeline.left", "Detailed Daily History")
    ]
    
    var body: some View {
        ZStack {
            BackgroundView().ignoresSafeArea()
            
            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 20) {
                        heroSection
                        unlockedFeaturesSection
                        Spacer(minLength: 150)
                    }
                    .opacity(appearanceOpacity)
                }
            }
            
            bottomManageBar
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar { topToolbar }
        .onAppear {
            withAnimation(.easeIn(duration: 0.6)) { appearanceOpacity = 1 }
        }
    }
}

// MARK: - UI Components
extension ManagePayView {
    
    private var heroSection: some View {
        VStack(spacing: 15) {
            ZStack {
                HyperspaceBackground()
                    .frame(height: 250)
                    .rotationEffect(.degrees(appearanceOpacity * 45))
                    .animation(.linear(duration: 20).repeatForever(autoreverses: false), value: appearanceOpacity)
                
                SpinningModelView(modelName: colorScheme == .dark ? "monodark.usdz" : "mono.usdz")
                    .frame(width: 160, height: 160)
                    .background(
                        Circle()
                            .fill(currentTheme == .mono ? (colorScheme == .dark ? Color.white : Color.black) : currentTheme.accentColor)
                            .opacity(colorScheme == .dark ? 0.25 : 0.1)
                            .blur(radius: 30)
                            .frame(width: 120, height: 120)
                    )
            }
            
            Text("Mono Plus Active")
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundColor(.primary)
            
            Text("Thank you for supporting Mono\nEnjoy a simpler way to track spending")
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
                .padding(.horizontal, 30)
        }
        .padding(.top, 10)
    }
    
    private var unlockedFeaturesSection: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("UNLOCKED FEATURES")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.secondary)
                .tracking(1)
                .padding(.leading, 10)
                .padding(.bottom, 10)
            
            VStack(spacing: 0) {
                ForEach(Array(unlockedFeatures.enumerated()), id: \.element.title) { index, feature in
                    unlockedRow(icon: feature.icon, text: feature.title)
                    
                    if index < unlockedFeatures.count - 1 {
                        Divider().padding(.leading, 45).opacity(0.5)
                    }
                }
            }
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: 30)
                    .fill(colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 30)
                    .stroke(Color.primary.opacity(0.1), lineWidth: 1)
            )
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
    }
    
    private var bottomManageBar: some View {
        VStack {
            Spacer()
            VStack(spacing: 16) {
                Button(action: openSubscriptionManagement) {
                    Text("Manage Subscription")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(currentTheme == .mono ? (colorScheme == .dark ? .black : .white) : .white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 60)
                        .background(currentTheme.accentColor)
                        .cornerRadius(20)
                        .shadow(color: currentTheme.accentColor.opacity(0.3), radius: 15, y: 8)
                }

                #if DEBUG
                Button(action: debugCancelPremium) {
                    Text("DEBUG: Cancel Premium (Test only)")
                        .font(.system(size: 12))
                        .foregroundColor(.red.opacity(0.7))
                }
                #endif
            }
            .padding(.horizontal, 25)
            .padding(.bottom, 20)
            .padding(.top, 30)
            .background(
                LinearGradient(
                    colors: [
                        (colorScheme == .dark ? Color.black : Color.white).opacity(0),
                        (colorScheme == .dark ? Color.black : Color.white)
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
        ToolbarItem(placement: .navigationBarLeading) {
            Button(action: { dismiss() }) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(currentTheme.accentColor)
            }
        }
    }
}

// MARK: - Helpers & Logic
extension ManagePayView {
    
    private func unlockedRow(icon: String, text: String) -> some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .medium))
                .foregroundColor(currentTheme.accentColor)
                .frame(width: 24)
            
            Text(text)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundColor(.primary)
            
            Spacer()
            
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.green)
                .font(.system(size: 16))
        }
        .padding(.vertical, 10)
    }
    
    private func openSubscriptionManagement() {
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
            Task {
                try? await AppStore.showManageSubscriptions(in: windowScene)
            }
        }
    }
    
    private func debugCancelPremium() {
        withAnimation {
            storeManager.isPremium = false
            UserDefaults.standard.set(false, forKey: "isPremiumUser")
            dismiss()
        }
    }
}
