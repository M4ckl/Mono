import SwiftUI
import SwiftData

/// Settings → Widget: what the small and medium widgets show, 2–3 blocks for the large one, the currency of every
/// amount and the widget's look. Single choices are system menus (`SettingsMenuPicker`).
struct WidgetSettingsView: View {
    @Bindable var viewModel: SettingsViewModel
    @Query(sort: SpendingBlock.displayOrder) private var blocks: [SpendingBlock]

    private var blockIDs: [UUID] { blocks.map(\.id) }

    var body: some View {
        SettingsSubpage(title: "WIDGET") {
            SettingsCard(title: "Small and medium", detail: "Spent this month: all blocks or one block. Medium adds a chart and needs, extra, wants.") {
                sourceRow(.small, title: "Small widget")
                sourceRow(.medium, title: "Medium widget")
            }
            largeCard
            SettingsCard(title: "Look", detail: "Every widget amount is converted to this currency.") {
                SettingsMenuPicker(
                    title: "Currency",
                    options: currencyOptions,
                    selection: $viewModel.widgetCurrency,
                    label: { Text(verbatim: $0.rawValue) }
                )
                SettingsMenuPicker(
                    title: "Theme",
                    options: WidgetSettings.Theme.allCases,
                    selection: $viewModel.widgetTheme,
                    label: themeName
                )
            }
        }
        .sensoryFeedback(.selection, trigger: viewModel.widget)
    }

    /// The main currencies, plus the current one if it was removed from them.
    private var currencyOptions: [Currency] {
        let main = viewModel.mainCurrencies
        return main.contains(viewModel.widgetCurrency) ? main : [viewModel.widgetCurrency] + main
    }

    private func themeName(_ theme: WidgetSettings.Theme) -> Text {
        switch theme {
        case .system: Text("Automatic")
        case .light: Text("Light")
        case .dark: Text("Dark")
        }
    }

    private func sourceRow(_ size: WidgetSettings.Size, title: LocalizedStringKey) -> some View {
        SettingsMenuPicker(
            title: title,
            options: [.total] + blocks.map { .block($0.id) },
            selection: Binding(
                get: { viewModel.widgetSource(for: size, among: blockIDs) },
                set: { viewModel.setWidgetSource($0, for: size) }
            ),
            label: sourceName
        )
    }

    private func sourceName(_ source: WidgetSettings.Source) -> Text {
        switch source {
        case .total: Text("All blocks")
        case let .block(id): Text(verbatim: blocks.first { $0.id == id }?.name ?? "")
        }
    }

    private var largeCard: some View {
        SettingsCard(title: "Large widget", detail: "Choose 2 or 3 blocks, each shown like the medium widget.") {
            if blocks.isEmpty {
                Text("NO BLOCKS YET")
                    .scaledFont(size: 14, weight: .bold)
                    .tracking(1)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            ForEach(blocks) { block in
                WidgetOptionRow(isOn: viewModel.isInLargeWidget(block.id, among: blockIDs),
                                isEnabled: viewModel.canToggleLargeBlock(block.id, among: blockIDs)) {
                    viewModel.toggleLargeBlock(block.id, among: blockIDs)
                } label: {
                    WidgetBlockLabel(block: block)
                }
            }
        }
    }
}

private struct WidgetBlockLabel: View {
    let block: SpendingBlock

    var body: some View {
        HStack(spacing: 12) {
            Text(verbatim: block.name)
                .scaledFont(size: 16, weight: .semibold)
                .lineLimit(1)
            Text(verbatim: block.currency)
                .scaledFont(size: 14)
                .foregroundStyle(.secondary)
        }
    }
}

private struct WidgetOptionRow<Label: View>: View {
    let isOn: Bool
    let isEnabled: Bool
    let action: () -> Void
    @ViewBuilder let label: Label

    var body: some View {
        Button {
            withAnimation(.smooth(duration: 0.3)) { action() }
        } label: {
            HStack(spacing: 12) {
                label
                Spacer(minLength: 8)
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .scaledFont(size: 20)
                    .foregroundStyle(isOn ? .primary : .secondary)
                    .contentTransition(.symbolEffect(.replace))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(.rect)
            .secondaryBlock()
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .opacity(isEnabled ? 1 : 0.4)
        .disabled(!isEnabled)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
