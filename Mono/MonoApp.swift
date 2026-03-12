import SwiftUI
import SwiftData

@main
struct MonoApp: App {
    @State private var storeManager = StoreManager.shared
    @AppStorage("appTheme") private var currentTheme: AppTheme = .mono

    var body: some Scene {
        WindowGroup {
            MonoMainView()
                .environment(storeManager)
                .onAppear {
                    if !storeManager.isPremium && currentTheme != .mono {
                        currentTheme = .mono
                    }
                }
        }
        .modelContainer(for: SpendingBlock.self)
    }
}
