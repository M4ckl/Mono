import SwiftUI

/// Settings → iCloud Backup → Restore an earlier backup: the last backups in iCloud; tapping one asks, then
/// replaces all data on this iPhone with it.
struct BackupHistorySettingsView: View {
    @Bindable var viewModel: SettingsViewModel

    var body: some View {
        SettingsSubpage(title: "EARLIER BACKUPS") {
            SettingsCard(title: "iCloud backups", detail: "Mono keeps your last backups. Tap one to replace the data on this iPhone with it.") {
                if viewModel.isLoadingBackupHistory && viewModel.backupHistory.isEmpty {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: 52)
                } else if viewModel.backupHistory.isEmpty {
                    Text("There's no Mono backup in your iCloud yet.")
                        .scaledFont(size: 15)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 52)
                } else {
                    ForEach(viewModel.backupHistory) { entry in
                        Button { viewModel.askToRestore(entry) } label: { row(for: entry.info) }
                            .buttonStyle(.plain)
                            .foregroundStyle(.primary)
                    }
                }
            }
            .disabled(viewModel.cloudBackupState.isBusy)
        }
        .privacyCover()
        .task { await viewModel.loadBackupHistory() }
        .alert("Restore from iCloud?", isPresented: $viewModel.showEarlierRestoreAlert, presenting: viewModel.earlierRestoreEntry) { _ in
            Button("Cancel", role: .cancel) { }
            Button("Restore", role: .destructive) { Task { await viewModel.restoreEarlier() } }
        } message: { entry in
            Text("Every block and expense on this iPhone will be replaced with the backup from \(entry.info.createdAt, format: .dateTime.day().month().year().hour().minute()) (blocks: \(entry.info.blockCount), expenses: \(entry.info.expenseCount)).")
        }
        .errorAlert($viewModel.historyErrorMessage)
    }

    private func row(for info: CloudBackupInfo) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(info.createdAt, format: .dateTime.day().month(.abbreviated).year().hour().minute())
                .scaledFont(size: 16, weight: .semibold)
            Text("\(info.blockCount) blocks · \(info.expenseCount) expenses")
                .scaledFont(size: 14)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .frame(minHeight: 52)
        .contentShape(.rect)
        .secondaryBlock()
        .accessibilityElement(children: .combine)
    }
}
