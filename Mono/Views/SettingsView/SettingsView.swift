import SwiftUI

/// Opened from the Trends top bar (a sheet) or the Blocks pane in two-pane mode (in place):
/// main currencies, language, the widget, iCloud Backup, data, and the Privacy / Support links.
struct SettingsView: View {
    @Bindable var viewModel: SettingsViewModel
    /// In place of the sheet's `dismiss` when shown inside a pane.
    var onClose: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.presentsInPane) private var presentsInPane
    /// iPhone Duo's vertical bar shows only system buttons.
    @State private var isToolbarVertical = false
    @State private var isLanguageListOpen = false

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    currenciesCard
                    languageCard
                    widgetCard
                    if viewModel.hasCloudBackup {
                        backupCard
                    }
                    dataCard
                    links
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .readableColumn(maxWidth: 560)
            }
            .background(Color.monoBackground.ignoresSafeArea())
            .readsVerticalToolbar($isToolbarVertical)
            .navigationTitle("SETTINGS")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: SettingsPage.self) { page in
                switch page {
                case .widget: WidgetSettingsView(viewModel: viewModel)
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
        .sensoryFeedback(.selection, trigger: viewModel.mainCurrencies)
        .sensoryFeedback(.selection, trigger: viewModel.language)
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
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                sectionHeader("Main currencies", detail: "Choose 3 to 5. They appear in every currency menu.")
                Spacer(minLength: 12)
                expandButton
            }

            VStack(spacing: 8) {
                ForEach(viewModel.visibleCurrencies, id: \.self) { currency in
                    currencyRow(currency)
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
                }
            }
            .clipped()
        }
        .padding(20)
        .glassCard()
    }

    private var expandButton: some View {
        Button {
            withAnimation(.smooth(duration: 0.35)) { viewModel.toggleShowsAllCurrencies() }
        } label: {
            Image(systemName: "chevron.down")
                .scaledFont(size: 14, weight: .bold)
                .rotationEffect(.degrees(viewModel.showsAllCurrencies ? 180 : 0))
                .frame(width: 36, height: 36)
                .secondaryBlock(cornerRadius: 18)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(viewModel.showsAllCurrencies ? Text("Show fewer currencies") : Text("Show all currencies"))
    }

    private func currencyRow(_ currency: Currency) -> some View {
        let isSelected = viewModel.isSelected(currency)
        return Button {
            withAnimation(.smooth(duration: 0.2)) { viewModel.toggle(currency) }
        } label: {
            HStack(spacing: 12) {
                Text(verbatim: currency.rawValue)
                    .scaledFont(size: 16, weight: .semibold)
                    .frame(minWidth: 44, alignment: .leading)
                Text(currency.name)
                    .scaledFont(size: 15)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .scaledFont(size: 20)
                    .foregroundStyle(isSelected ? .primary : .tertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(.rect)
            .secondaryBlock()
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .opacity(viewModel.canToggle(currency) ? 1 : 0.4)
        .disabled(!viewModel.canToggle(currency))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(viewModel.canToggle(currency) ? Text(verbatim: "") : Text("Choose 3 to 5. They appear in every currency menu."))
    }

    /// Inline rows, not a `Menu`: changing the language re-renders the whole sheet with the new locale,
    /// which left the menu's floating label stuck in place while the list scrolled.
    private var languageCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                sectionHeader("Language", detail: nil)
                Spacer(minLength: 12)
                languageExpandButton
            }

            VStack(spacing: 8) {
                ForEach(isLanguageListOpen ? AppLanguage.allCases : [viewModel.language]) { language in
                    languageRow(language)
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
                }
            }
            .clipped()
        }
        .padding(20)
        .glassCard()
    }

    private var languageExpandButton: some View {
        Button {
            withAnimation(.smooth(duration: 0.35)) { isLanguageListOpen.toggle() }
        } label: {
            Image(systemName: "chevron.down")
                .scaledFont(size: 14, weight: .bold)
                .rotationEffect(.degrees(isLanguageListOpen ? 180 : 0))
                .frame(width: 36, height: 36)
                .secondaryBlock(cornerRadius: 18)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isLanguageListOpen ? Text("Show fewer languages") : Text("Show all languages"))
    }

    private func languageRow(_ language: AppLanguage) -> some View {
        let isSelected = viewModel.language == language
        return Button {
            if isLanguageListOpen {
                viewModel.language = language
                withAnimation(.smooth(duration: 0.35)) { isLanguageListOpen = false }
            } else {
                withAnimation(.smooth(duration: 0.35)) { isLanguageListOpen = true }
            }
        } label: {
            HStack(spacing: 12) {
                languageName(language)
                    .scaledFont(size: 16, weight: .semibold)
                Spacer(minLength: 8)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .scaledFont(size: 20)
                    .foregroundStyle(isSelected ? .primary : .tertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(.rect)
            .secondaryBlock()
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func languageName(_ language: AppLanguage) -> Text {
        if let name = language.nativeName {
            Text(verbatim: name)
        } else {
            Text("System")
        }
    }

    private var widgetCard: some View {
        NavigationLink(value: SettingsPage.widget) {
            HStack(alignment: .center) {
                sectionHeader("Widget", detail: "Choose what the home screen widget shows.")
                Spacer(minLength: 12)
                Image(systemName: "chevron.right")
                    .scaledFont(size: 14, weight: .bold)
                    .foregroundStyle(.secondary)
            }
            .padding(20)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .glassCard()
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
                backupButton("Back Up Now", systemImage: "icloud.and.arrow.up", isBusy: viewModel.cloudBackupState == .backingUp) {
                    Task { await viewModel.backUpNow() }
                }
                backupButton("Restore from iCloud", systemImage: "icloud.and.arrow.down", isBusy: viewModel.cloudBackupState == .restoring) {
                    Task { await viewModel.askToRestoreBackup() }
                }
            }
            .disabled(viewModel.cloudBackupState.isBusy)
        }
        .padding(20)
        .glassCard()
    }

    private var lastBackupRow: some View {
        HStack(spacing: 12) {
            Text("Last backup")
                .scaledFont(size: 15)
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            if viewModel.cloudBackupState == .loading {
                ProgressView()
            } else if let date = viewModel.lastBackupAt {
                Text(date, format: .dateTime.day().month().year().hour().minute())
                    .scaledFont(size: 15, weight: .semibold)
            } else {
                Text("Never")
                    .scaledFont(size: 15, weight: .semibold)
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
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .contentShape(.rect)
                    .secondaryBlock()
            }
            .buttonStyle(.plain)
        }
        .padding(20)
        .glassCard()
    }

    private var links: some View {
        let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 24))
        return layout {
            if let url = AppLinks.privacyPolicy {
                Link("Privacy Policy", destination: url)
                    .frame(minHeight: 44)
            }
            if let url = AppLinks.support {
                Link("Support", destination: url)
                    .frame(minHeight: 44)
            }
        }
        .scaledFont(size: 12, weight: .medium)
        .foregroundStyle(.secondary)
        .padding(.top, 8)
    }
}

private enum SettingsPage: Hashable {
    case widget
}
