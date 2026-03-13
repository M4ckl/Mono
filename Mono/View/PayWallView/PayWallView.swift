import SwiftUI
import StoreKit

// MARK: - Model of Data and for Fetures
struct PremiumFeature: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    let description: String
}

// MARK: - Feature Row
struct FeatureRow: View {
    let feature: PremiumFeature
    let theme: AppTheme
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: feature.icon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(theme.accentColor)
                .frame(width: 30, height: 30)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(feature.title)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(colorScheme == .dark ? .white : .black)
                
                Text(feature.description)
                    .font(.system(size: 14, weight: .regular, design: .rounded))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 8)
    }
}

// MARK: - Paywall View
struct PaywallView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) var colorScheme
    @AppStorage("appTheme") private var currentTheme: AppTheme = .mono
    
    @State private var appearanceOpacity: Double = 0
    @State private var appearanceOffset: CGFloat = 30
    
    @State private var showError: Bool = false
    @State private var errorMessage: String = ""

    private let features: [PremiumFeature] = [
        PremiumFeature(icon: "square.grid.2x2.fill", title: "Up to 3 Spending Blocks", description: "Organize your finances with more categories."),
        PremiumFeature(icon: "sparkles", title: "Smart Analytics", description: "Deep insights into your spending habits."),
        PremiumFeature(icon: "paintpalette.fill", title: "5 Exclusive Themes", description: "Personalize Mono with premium color schemes."),
        PremiumFeature(icon: "calendar.day.timeline.left", title: "Daily History", description: "Detailed daily breakdown of your transactions.")
    ]
    
    var body: some View {
        ZStack {
            BackgroundView().ignoresSafeArea()
            
            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 20) {
                        heroSection
                        featuresSection
                        Spacer(minLength: 150)
                    }
                    .opacity(appearanceOpacity)
                    .offset(y: appearanceOffset)
                }
            }
            
            bottomPurchaseBar
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar { topToolbar }
        .onAppear(perform: animateAppearance)
        .alert("Payment Error", isPresented: $showError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
    }
}

// MARK: - UI Components
extension PaywallView {
    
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
            
            Text("Finance without complexity")
                .font(.system(size: 24, weight: .bold))
                .multilineTextAlignment(.center)
                .foregroundColor(.primary)
        }
    }
    
    private var featuresSection: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("FEATURES")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.secondary)
                .tracking(1)
                .padding(.leading, 10)
                .padding(.bottom, 10)
            
            VStack(alignment: .leading, spacing: 0) {

                ForEach(Array(features.enumerated()), id: \.element.id) { index, feature in
                    FeatureRow(feature: feature, theme: currentTheme)

                    if index < features.count - 1 {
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
    }
    
    private var bottomPurchaseBar: some View {
        VStack {
            Spacer()
            VStack(spacing: 16) {
                purchaseButton
                
                Button(action: restorePurchases) {
                    Text("Restore Purchases")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.secondary)
                }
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
    
    private var purchaseButton: some View {
        Button(action: purchaseAction) {
            HStack {
                Text("Purchase for ")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                Spacer()
                
                if let product = StoreManager.shared.products.first {
                    Text("\(product.displayPrice) / month")
                        .font(.system(size: 18, weight: .medium, design: .rounded))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(.black.opacity(0.2)))
                } else {
                    ProgressView().tint(.white)
                }
            }
            .foregroundColor(currentTheme == .mono ? (colorScheme == .dark ? .black : .white) : .white)
            .padding(.horizontal, 25)
            .frame(maxWidth: .infinity)
            .frame(height: 65)
            .background(currentTheme.accentColor)
            .cornerRadius(25)
            .shadow(color: currentTheme.accentColor.opacity(0.3), radius: 15, y: 8)
        }
        .onAppear {
            Task { await StoreManager.shared.loadProducts() }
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
        ToolbarItem(placement: .principal) {
            Text("MONO PLUS")
                .font(.system(size: 14, weight: .black))
                .tracking(2)
                .foregroundColor(.primary)
        }
    }
}

// MARK: - Logic
extension PaywallView {
    private func animateAppearance() {
        withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
            appearanceOpacity = 1
            appearanceOffset = 0
        }
    }
    
    private func purchaseAction() {
        Task {
            if let product = StoreManager.shared.products.first {
                do {
                    try await StoreManager.shared.purchase(product)
                    if StoreManager.shared.isPremium { dismiss() }
                } catch {
                    errorMessage = error.localizedDescription
                    showError = true
                }
            }
        }
    }
    
    private func restorePurchases() {
        Task {
            do {
                try await StoreManager.shared.restorePurchases()
                if StoreManager.shared.isPremium { dismiss() }
            } catch {
                errorMessage = "Failed to restore: \(error.localizedDescription)"
                showError = true
            }
        }
    }
}
