import SwiftUI
import SwiftData

@main
struct MonoApp: App {
    var body: some Scene {
        WindowGroup {
            MonoMainView()
        }
        .modelContainer(for: SpendingBlock.self)
    }
}
