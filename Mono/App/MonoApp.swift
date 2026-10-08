import SwiftUI
import SwiftData

@main
struct MonoApp: App {
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding: Bool = false
    
    private let container: ModelContainer
    private let dependencies: AppDependencies
    
    init() {
        do {
            container = try ModelContainer(for: SpendingBlock.self)
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
        dependencies = AppDependencies(context: container.mainContext)    }
    
    var body: some Scene {
        WindowGroup {
            Group {
                if hasSeenOnboarding {
                    MonoMainView(viewModel: MonoMainViewModel(blocks: dependencies.blocks, expenses: dependencies.expenses))
                } else {
                    OnboardingView {
                        withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                            hasSeenOnboarding = true
                        }
                    }
                }
            }
        }
        .modelContainer(container)
        .environment(dependencies)
    }
}
