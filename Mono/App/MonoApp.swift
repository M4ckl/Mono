import SwiftUI
import SwiftData
import os

@main
struct MonoApp: App {
    @AppStorage(AppStorageKeys.hasSeenOnboarding) private var hasSeenOnboarding: Bool = false
    @AppStorage(AppStorageKeys.appLanguage) private var language: AppLanguage = .system

    /// Opened after the first frame, not in `init`: a backup or migration would otherwise hold the
    /// system launch screen. `.failed` shows `DatabaseErrorView` and never falls back to a fresh store,
    /// so the user's on-disk data is left untouched.
    @State private var store: StoreState = .loading

    var body: some Scene {
        WindowGroup {
            Group {
                switch store {
                case .loading:
                    LaunchView()
                case let .ready(container, dependencies, mainViewModel):
                    rootView(mainViewModel)
                        .modelContainer(container)
                        .environment(dependencies)
                case .failed:
                    DatabaseErrorView()
                }
            }
            .task { await openStore() }
            .environment(\.locale, language.locale ?? .autoupdatingCurrent)
        }
    }

    @ViewBuilder
    private func rootView(_ mainViewModel: MonoMainViewModel) -> some View {
        if hasSeenOnboarding {
            MonoMainView(viewModel: mainViewModel)
        } else {
            OnboardingView {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                    hasSeenOnboarding = true
                }
            }
        }
    }

    /// Stays on the main actor: the schema models and the migration stage are main-actor isolated.
    private func openStore() async {
        guard case .loading = store else { return }
        await Task.yield()
        do {
            let container = try ModelContainer.mono(inMemory: LaunchArguments.isUITesting)
            let dependencies = AppDependencies(context: container.mainContext)
            let settings = dependencies.settings
            let mainViewModel = MonoMainViewModel(
                blocks: dependencies.blocks,
                expenses: dependencies.expenses,
                defaultCurrency: { settings.mainCurrencies.first ?? .pln }
            )
            store = .ready(container, dependencies, mainViewModel)
        } catch {
            Logger.persistence.fault("Failed to create ModelContainer: \(error)")
            store = .failed
        }
    }
}

private enum StoreState {
    case loading
    /// Built once here, not in `body`, so scene updates don't recreate the main view model.
    case ready(ModelContainer, AppDependencies, MonoMainViewModel)
    case failed
}
