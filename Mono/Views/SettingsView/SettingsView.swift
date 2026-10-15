import SwiftUI

/// Opened from the Trends top bar: main currencies, language, and the Privacy / Support links.
struct SettingsView: View {
    @Bindable var viewModel: SettingsViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    currenciesCard
                    languageCard
                    links
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }
            .background(Color.monoBackground.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("SETTINGS")
                        .scaledFont(size: 16, weight: .bold)
                        .tracking(2)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    GlassCircleButton(systemName: "xmark", label: "Close") { dismiss() }
                }
                .sharedBackgroundVisibility(.hidden)
            }
        }
        .sensoryFeedback(.selection, trigger: viewModel.mainCurrencies)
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
                        .transition(.opacity.combined(with: .move(edge: .top)))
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
    }

    private var languageCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("Language", detail: nil)

            Menu {
                Picker("Language", selection: $viewModel.language) {
                    ForEach(AppLanguage.allCases) { languageName($0).tag($0) }
                }
            } label: {
                HStack {
                    languageName(viewModel.language)
                        .scaledFont(size: 16, weight: .semibold)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .scaledFont(size: 13, weight: .bold)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .contentShape(.rect)
                .secondaryBlock()
            }
            .tint(.primary)
            .foregroundStyle(.primary)
        }
        .padding(20)
        .glassCard()
    }

    private func languageName(_ language: AppLanguage) -> Text {
        if let name = language.nativeName {
            Text(verbatim: name)
        } else {
            Text("System")
        }
    }

    private func sectionHeader(_ title: LocalizedStringKey, detail: LocalizedStringKey?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .scaledFont(size: 13, weight: .bold)
                .textCase(.uppercase)
                .tracking(1)
            if let detail {
                Text(detail)
                    .scaledFont(size: 13)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var links: some View {
        HStack(spacing: 24) {
            if let url = AppLinks.privacyPolicy {
                Link("Privacy Policy", destination: url)
            }
            if let url = AppLinks.support {
                Link("Support", destination: url)
            }
        }
        .scaledFont(size: 12, weight: .medium)
        .foregroundStyle(.secondary)
        .padding(.top, 8)
    }
}
