import SwiftUI
import StoreKit

// MARK: - Feature Row
struct FeatureRow: View {
    let icon: String
    let title: String
    let description: String
    let theme: AppTheme
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(theme.accentColor)
                .frame(width: 30, height: 30)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(colorScheme == .dark ? .white : .black)
                
                Text(description)
                    .font(.system(size: 14, weight: .regular, design: .rounded))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 8)
    }
}

struct PaywallView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) var colorScheme
    @AppStorage("appTheme") private var currentTheme: AppTheme = .mono
    @State private var appearanceOpacity: Double = 0
    @State private var appearanceOffset: CGFloat = 30
    
    var body: some View {
        ZStack {
            BackgroundView()
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 20) {
                        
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
                        
                        VStack(alignment: .leading, spacing: 5) {
                            Text("FEATURES")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.secondary)
                                .tracking(1)
                                .padding(.leading, 10)
                                .padding(.bottom, 10)
                            
                            VStack(alignment: .leading, spacing: 0) {
                                FeatureRow(icon: "square.grid.2x2.fill",
                                           title: "Up to 3 Spending Blocks",
                                           description: "Organize your finances with more categories.",
                                           theme: currentTheme)
                                
                                Divider().padding(.leading, 45).opacity(0.5)
                                
                                FeatureRow(icon: "sparkles",
                                           title: "Smart Analytics",
                                           description: "Deep insights into your spending habits.",
                                           theme: currentTheme)
                                
                                Divider().padding(.leading, 45).opacity(0.5)
                                
                                FeatureRow(icon: "paintpalette.fill",
                                           title: "5 Exclusive Themes",
                                           description: "Personalize Mono with premium color schemes.",
                                           theme: currentTheme)
                                
                                Divider().padding(.leading, 45).opacity(0.5)
                                
                                FeatureRow(icon: "calendar.day.timeline.left",
                                           title: "Daily History",
                                           description: "Detailed daily breakdown of your transactions.",
                                           theme: currentTheme)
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
                        
                        Spacer(minLength: 150)
                    }
                    .opacity(appearanceOpacity)
                    .offset(y: appearanceOffset)
                }
            }
            
            VStack {
                Spacer()
                VStack(spacing: 16) {
                    Button(action: {
                        Task {
                            if let product = StoreManager.shared.products.first {
                                await StoreManager.shared.purchase(product)
                                if StoreManager.shared.isPremium {
                                    dismiss()
                                }
                            }
                        }
                    }) {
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
                        Task {
                            await StoreManager.shared.loadProducts()
                        }
                    }
                    
                    Button(action: {
                        Task {
                            await StoreManager.shared.restorePurchases()
                            
                            if StoreManager.shared.isPremium {
                                dismiss()
                            }
                        }
                    }) {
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
                            colorScheme == .dark ? Color.black.opacity(0) : Color.white.opacity(0),
                            colorScheme == .dark ? Color.black : Color.white
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .ignoresSafeArea()
                )
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button(action: { dismiss() }) {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 17, weight: .bold))
                    }
                }
            }
            
            ToolbarItem(placement: .principal) {
                Text("MONO PLUS")
                    .font(.system(size: 14, weight: .black))
                    .tracking(2)
                    .foregroundColor(.primary)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                appearanceOpacity = 1
                appearanceOffset = 0
            }
        }
    }
}

