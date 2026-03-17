import SwiftUI
import SwiftData

@main
struct MonoApp: App {
    @State private var storeManager = StoreManager.shared
    
    @AppStorage("appTheme") private var currentTheme: AppTheme = .mono
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding: Bool = false

    var body: some Scene {
        WindowGroup {
            Group {
                if hasSeenOnboarding {
                    MonoMainView()
                        .environment(storeManager)
                        .onAppear {
                            if !storeManager.isPremium && currentTheme != .mono {
                                currentTheme = .mono
                            }
                        }
                } else {
                    OnboardingView {
                        withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                            hasSeenOnboarding = true
                        }
                    }
                }
            }
        }
        .modelContainer(for: SpendingBlock.self)
    }
}
