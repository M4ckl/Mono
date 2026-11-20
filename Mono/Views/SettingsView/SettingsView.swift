import SwiftUI

/// Opened from the Trends top bar (a sheet) or the Blocks pane in two-pane mode (in place):
/// main currencies, language, the widget, iCloud Backup, data, and the Privacy / Support links.
struct SettingsView: View {
    @Bindable var viewModel: SettingsViewModel
    /// In place of the sheet's `dismiss` when shown inside a pane.
    var onClose: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(\.presentsInPane) private var presentsInPane
    @Environment(\.colorScheme) private var colorScheme
    /// iPhone Duo's vertical bar shows only system buttons.
    @State private var isToolbarVertical = false

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    currenciesCard
                    languageCard
                    appearanceCard
                    widgetCard
                    if viewModel.hasCloudBackup {
                        backupCard
                    }
                    aboutCard
                    dataCard
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .readableColumn(maxWidth: 560)
            }
            .settlesMenus()
            .background(Color.monoBackground.ignoresSafeArea())
            .readsVerticalToolbar($isToolbarVertical)
            .navigationTitle("SETTINGS")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: SettingsPage.self) { page in
                switch page {
                case .currencies: CurrenciesSettingsView(viewModel: viewModel)
                case .widget: WidgetSettingsView(viewModel: viewModel)
                case .backupHistory: BackupHistorySettingsView(viewModel: viewModel)
                }
            }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    ScreenTitle("SETTINGS")
                }
                TopBarButton(
                    "Close",
                    systemImage: "xmark",
                    placement: .cancellationAction,
                    usesSystemStyle: isToolbarVertical || presentsInPane,
                    action: close
                )
            }
        }
        .sensoryFeedback(.selection, trigger: viewModel.usesLighterGlass)
        .sensoryFeedback(.success, trigger: viewModel.erasedCount)
        .alert("Erase All Data?", isPresented: $viewModel.showEraseAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Erase", role: .destructive) { viewModel.eraseAll() }
        } message: {
            Text("This permanently deletes every block, expense and backup on this iPhone. Settings stay.")
        }
        .alert("Restore from iCloud?", isPresented: $viewModel.showRestoreAlert, presenting: viewModel.latestCloudBackup) { _ in
            Button("Cancel", role: .cancel) { }
            Button("Restore", role: .destructive) { Task { await viewModel.restore() } }
        } message: { backup in
            Text("Every block and expense on this iPhone will be replaced with the backup from \(backup.createdAt, format: .dateTime.day().month().year().hour().minute()) (blocks: \(backup.blockCount), expenses: \(backup.expenseCount)).")
        }
        .alert("Replace the iCloud backup?", isPresented: $viewModel.showReplaceAlert, presenting: viewModel.replaceWarning) { _ in
            Button("Cancel", role: .cancel) { }
            Button("Replace", role: .destructive) { Task { await viewModel.replaceBackup() } }
        } message: { warning in
            Text("iCloud has \(warning.iCloudExpenses) expenses, this iPhone has \(warning.localExpenses). Earlier backups stay in the backup history.")
        }
        .task { await viewModel.loadCloudBackup() }
        .sensoryFeedback(.success, trigger: viewModel.backedUpCount)
        .sensoryFeedback(.success, trigger: viewModel.restoredCount)
        .errorAlert($viewModel.errorMessage)
        .onChange(of: viewModel.erasedCount) { close() }
        .onChange(of: viewModel.restoredCount) { close() }
    }

    private func close() {
        if let onClose { onClose() } else { dismiss() }
    }
}

extension SettingsView {

    private var currenciesCard: some View {
        SettingsCard(title: "Main currencies", detail: "Choose 3 to 5 and set your own exchange rates.") {
            NavigationLink(value: SettingsPage.currencies) {
                SettingsValueRow(title: "Currencies", value: Text(verbatim: viewModel.mainCurrenciesSummary))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.primary)
        }
    }

    /// Applied by `SettingsMenuPicker` after the menu closes (a new language re-renders the whole sheet).
    private var languageCard: some View {
        SettingsCard(title: "Language") {
            SettingsMenuPicker(
                title: "App language",
                options: AppLanguage.allCases,
                selection: $viewModel.language,
                label: languageName
            )
        }
    }

    private func languageName(_ language: AppLanguage) -> Text {
        if let name = language.nativeName {
            Text(verbatim: name)
        } else {
            Text("System")
        }
    }

    private var appearanceCard: some View {
        SettingsCard(title: "Appearance", detail: "Dark mode only: glass blocks get a lighter tint.") {
            Toggle(isOn: $viewModel.usesLighterGlass.animation(.smooth(duration: 0.4))) {
                Text("Lighter Glass")
                    .scaledFont(size: 16, weight: .semibold)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 52)
            .secondaryBlock()
        }
    }

    private var widgetCard: some View {
        SettingsCard(title: "Widget", detail: "Choose what the home screen widget shows.") {
            NavigationLink(value: SettingsPage.widget) {
                SettingsValueRow(title: "Home Screen Widget")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.primary)
        }
    }

    private func sectionHeader(_ title: LocalizedStringKey, detail: LocalizedStringKey?) -> some View {
        SettingsSectionHeader(title: title, detail: detail)
    }

    private var backupCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("iCloud Backup", detail: "Saves every block and its full expense history to your private iCloud, so you can restore them on a new iPhone.")

            VStack(spacing: 8) {
                lastBackupRow
                Toggle(isOn: $viewModel.isAutomaticBackup) {
                    Text("Back Up Daily")
                        .scaledFont(size: 16, weight: .semibold)
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 52)
                .secondaryBlock()
                if viewModel.isAutomaticPaused {
                    Text("Automatic backup paused: iCloud has more data than this iPhone. Back up manually or restore.")
                        .scaledFont(size: 13)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                }
                backupButton("Back Up Now", systemImage: "icloud.and.arrow.up", isBusy: viewModel.cloudBackupState == .backingUp) {
                    Task { await viewModel.backUpNow() }
                }
                backupButton("Restore from iCloud", systemImage: "icloud.and.arrow.down", isBusy: viewModel.cloudBackupState == .restoring) {
                    Task { await viewModel.askToRestoreBackup() }
                }
                NavigationLink(value: SettingsPage.backupHistory) {
                    SettingsValueRow(title: "Restore an earlier backup", systemImage: "clock.arrow.circlepath")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.primary)
            }
            .disabled(viewModel.cloudBackupState.isBusy)
        }
        .padding(20)
        .glassCard()
    }

    /// One line: the date steps down to a shorter form, then shrinks, before it would wrap.
    private var lastBackupRow: some View {
        HStack(spacing: 12) {
            Text("Last backup")
                .scaledFont(size: 15)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .fixedSize()
            Spacer(minLength: 8)
            if viewModel.cloudBackupState == .loading {
                ProgressView()
            } else if let date = viewModel.lastBackupAt {
                ViewThatFits(in: .horizontal) {
                    Text(date, format: .dateTime.day().month(.abbreviated).year().hour().minute())
                    Text(date, format: .dateTime.day().month(.twoDigits).year(.twoDigits).hour().minute())
                }
                .scaledFont(size: 15, weight: .semibold)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            } else {
                Text("Never")
                    .scaledFont(size: 15, weight: .semibold)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }

    private func backupButton(_ title: LocalizedStringKey, systemImage: String, isBusy: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .scaledFont(size: 16, weight: .semibold)
                    .accessibilityHidden(true)
                Text(title)
                    .scaledFont(size: 16, weight: .semibold)
                Spacer(minLength: 0)
                if isBusy {
                    ProgressView()
                }
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 52)
            .contentShape(.rect)
            .secondaryBlock()
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
    }

    private var dataCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("Data", detail: "Erasing deletes data on this iPhone only. Your iCloud backup stays.")

            Button(role: .destructive) {
                viewModel.askToEraseAllData()
            } label: {
                Text("Erase All Data")
                    .scaledFont(size: 16, weight: .semibold)
                    .foregroundStyle(Color.statusRed(for: colorScheme))
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .contentShape(.rect)
                    .secondaryBlock()
            }
            .buttonStyle(.plain)
        }
        .padding(20)
        .glassCard()
    }

    private var aboutCard: some View {
        SettingsCard(title: "About") {
            if let url = AppLinks.privacyPolicy {
                Link(destination: url) {
                    SettingsValueRow(title: "Privacy Policy", accessory: .none)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.primary)
            }
            if let url = AppLinks.support {
                Link(destination: url) {
                    SettingsValueRow(title: "Support", accessory: .none)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.primary)
            }
        }
    }
}

private enum SettingsPage: Hashable {
    case currencies, widget, backupHistory
}
