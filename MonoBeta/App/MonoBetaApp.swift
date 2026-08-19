import SwiftUI
import SwiftData

@main
struct MonoApp: App {
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding: Bool = false
    
    var body: some Scene {
        WindowGroup {
            Group {
                if hasSeenOnboarding {
                    MonoMainView()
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
