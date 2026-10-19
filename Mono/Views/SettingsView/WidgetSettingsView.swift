import SwiftUI
import SwiftData

/// Settings → Widget: all blocks or one block for the small and medium widgets, 2–3 blocks for the large one,
/// and the currency of the total.
struct WidgetSettingsView: View {
    @Bindable var viewModel: SettingsViewModel
    @Query(sort: SpendingBlock.displayOrder) private var blocks: [SpendingBlock]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.presentsInPane) private var presentsInPane
    /// iPhone Duo's vertical bar shows only system buttons.
    @State private var isToolbarVertical = false

    private var blockIDs: [UUID] { blocks.map(\.id) }
    private var usesSystemBar: Bool { isToolbarVertical || presentsInPane }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 20) {
                sourceCard(.small, title: "Small widget", detail: "Spent this month: all blocks or one block.")
                sourceCard(.medium, title: "Medium widget", detail: "Adds a chart and needs, extra, wants.")
                largeCard
                currencyCard
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .readableColumn(maxWidth: 560)
        }
        .background(Color.monoBackground.ignoresSafeArea())
        .navigationTitle("WIDGET")
        .navigationBarTitleDisplayMode(.inline)
        .onHorizontalSwipe(right: { dismiss() })
        // Its own glass Back on a horizontal bar; the system one in a vertical bar or a pane.
        .navigationBarBackButtonHidden(!usesSystemBar)
        .readsVerticalToolbar($isToolbarVertical)
        .toolbar {
            ToolbarItem(placement: .principal) {
                ScreenTitle("WIDGET")
            }
            if !usesSystemBar {
                TopBarButton("Back", systemImage: "chevron.left", placement: .topBarLeading, usesSystemStyle: false) { dismiss() }
            }
        }
        .sensoryFeedback(.selection, trigger: viewModel.widget)
    }
}

extension WidgetSettingsView {

    private func sourceCard(_ size: WidgetSettings.Size, title: LocalizedStringKey, detail: LocalizedStringKey) -> some View {
        let selected = viewModel.widgetSource(for: size, among: blockIDs)
        return card(title: title, detail: detail) {
            optionRow(isOn: selected == .total, isEnabled: true) {
                viewModel.setWidgetSource(.total, for: size)
            } label: {
                Text("All blocks").scaledFont(size: 16, weight: .semibold)
            }
            ForEach(blocks) { block in
                optionRow(isOn: selected == .block(block.id), isEnabled: true) {
                    viewModel.setWidgetSource(.block(block.id), for: size)
                } label: {
                    blockLabel(block)
                }
            }
        }
    }

    private var largeCard: some View {
        card(title: "Large widget", detail: "Choose 2 or 3 blocks, each shown like the medium widget.") {
            if blocks.isEmpty {
                Text("NO BLOCKS YET")
                    .scaledFont(size: 14, weight: .bold)
                    .tracking(1)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            ForEach(blocks) { block in
                optionRow(isOn: viewModel.isInLargeWidget(block.id, among: blockIDs),
                          isEnabled: viewModel.canToggleLargeBlock(block.id, among: blockIDs)) {
                    viewModel.toggleLargeBlock(block.id, among: blockIDs)
                } label: {
                    blockLabel(block)
                }
            }
        }
    }

    private var currencyCard: some View {
        card(title: "Currency", detail: "Every widget amount is converted to it.") {
            HStack {
                Text("Currency")
                    .scaledFont(size: 16, weight: .semibold)
                Spacer()
                CurrencyPicker(selection: $viewModel.widgetCurrency, size: 16)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 52)
            .secondaryBlock()
        }
    }

    private func card(title: LocalizedStringKey, detail: LocalizedStringKey,
                      @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SettingsSectionHeader(title: title, detail: detail)
            VStack(spacing: 8) { content() }
        }
        .padding(20)
        .glassCard()
    }

    private func blockLabel(_ block: SpendingBlock) -> some View {
        HStack(spacing: 12) {
            Text(verbatim: block.name)
                .scaledFont(size: 16, weight: .semibold)
                .lineLimit(1)
            Text(verbatim: block.currency)
                .scaledFont(size: 14)
                .foregroundStyle(.secondary)
        }
    }

    private func optionRow(isOn: Bool, isEnabled: Bool, action: @escaping () -> Void,
                           @ViewBuilder label: () -> some View) -> some View {
        Button {
            withAnimation(.smooth(duration: 0.2)) { action() }
        } label: {
            HStack(spacing: 12) {
                label()
                Spacer(minLength: 8)
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .scaledFont(size: 20)
                    .foregroundStyle(isOn ? .primary : .tertiary)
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
