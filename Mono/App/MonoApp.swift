import SwiftUI
import SwiftData
import UIKit
import os

@main
struct MonoApp: App {
    @AppStorage(AppStorageKeys.hasSeenOnboarding) private var hasSeenOnboarding: Bool = false
    @AppStorage(AppStorageKeys.appLanguage) private var language: AppLanguage = .system
    @AppStorage(AppStorageKeys.lighterGlass) private var usesLighterGlass = false
    @Environment(\.scenePhase) private var scenePhase

    /// Opened after the first frame, not in `init`: a backup or migration would otherwise hold the
    /// system launch screen. `.failed` shows `DatabaseErrorView` and never falls back to a fresh store,
    /// so the user's on-disk data is left untouched.
    @State private var store: StoreState = .loading
    /// The widget's link arrived before the store was ready (cold launch).
    @State private var pendingExpenseEntry = false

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
            .privacyCover()
            .task { await openStore() }
            .onOpenURL(perform: handle)
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { backUpIfDue() }
            }
            .environment(\.locale, language.locale ?? .autoupdatingCurrent)
            .environment(\.usesLighterGlass, usesLighterGlass)
        }
    }

    @ViewBuilder
    private func rootView(_ mainViewModel: MonoMainViewModel) -> some View {
        if hasSeenOnboarding {
            MonoMainView(viewModel: mainViewModel)
        } else {
            OnboardingView {
                withAnimation(.smooth(duration: 0.5)) {
                    hasSeenOnboarding = true
                }
            }
        }
    }

    /// Stays on the main actor: the schema models and the migration stage are main-actor isolated.
    private func openStore() async {
        guard case .loading = store else { return }
        await Task.yield()
        // Cancelled before the device was unlocked: stay on the launch screen; opening now would fail.
        guard await waitForProtectedData() else { return }
        do {
            let container = try ModelContainer.mono(inMemory: LaunchArguments.isUITesting)
            #if DEBUG
            if DemoData.isRequested { DemoData.seed(into: container.mainContext) }
            #endif
            let dependencies = AppDependencies(context: container.mainContext, isPersistent: !LaunchArguments.isUITesting)
            dependencies.widgetSync?.start()
            let settings = dependencies.settings
            let mainViewModel = MonoMainViewModel(
                blocks: dependencies.blocks,
                expenses: dependencies.expenses,
                defaultCurrency: { settings.defaultCurrency },
                mainCurrencies: { settings.mainCurrencies }
            )
            if pendingExpenseEntry {
                pendingExpenseEntry = false
                mainViewModel.requestExpenseEntry()
            }
            store = .ready(container, dependencies, mainViewModel)
            backUpIfDue()
        } catch {
            Logger.persistence.fault("Failed to create ModelContainer: \(error)")
            store = .failed
        }
    }
}

extension MonoApp {
    /// The store is `.completeUnlessOpen`-protected, so it can't be opened while the device is locked (a prewarmed launch).
    /// `false` when the wait was cancelled first.
    private func waitForProtectedData() async -> Bool {
        guard !UIApplication.shared.isProtectedDataAvailable else { return true }
        for await _ in NotificationCenter.default.notifications(named: UIApplication.protectedDataDidBecomeAvailableNotification) {
            return true
        }
        return false
    }

    /// The daily automatic iCloud backup (when turned on in Settings).
    private func backUpIfDue() {
        guard case let .ready(_, dependencies, _) = store, let cloudBackup = dependencies.cloudBackup else { return }
        Task { await cloudBackup.backUpIfDue() }
    }

    /// The widget opens `WidgetSnapshot.addExpenseURL`: go to the expense entry. Ignored during onboarding,
    /// which already ends on the expense entry.
    private func handle(_ url: URL) {
        guard WidgetSnapshot.isAddExpense(url), hasSeenOnboarding else { return }
        if case let .ready(_, _, mainViewModel) = store {
            mainViewModel.requestExpenseEntry()
        } else {
            pendingExpenseEntry = true
        }
    }
}

private enum StoreState {
    case loading
    /// Built once here, not in `body`, so scene updates don't recreate the main view model.
    case ready(ModelContainer, AppDependencies, MonoMainViewModel)
    case failed
}
