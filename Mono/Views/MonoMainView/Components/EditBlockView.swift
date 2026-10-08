import SwiftUI

struct EditBlockView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var viewModel: EditBlockViewModel
    @State private var didSave = false

    init(viewModel: EditBlockViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    nameSection.padding(.top, 10)
                    currencyRow
                    ratioSection
                    transactionsHeader.padding(.top, 10)

                    RecentTransactionsList(viewModel: viewModel)
                }
                .padding(.horizontal, 20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.monoBackground.ignoresSafeArea())
            .contentMargins(.bottom, 20, for: .scrollContent)
            .safeAreaInset(edge: .bottom) {
                if viewModel.hasChanges {
                    CapsuleButton(title: "SAVE CHANGES", isEnabled: viewModel.isValid, action: save)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 10)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: viewModel.isCurrencyChanged)
            .animation(.spring(response: 0.4, dampingFraction: 0.85), value: viewModel.hasChanges)
            .sensoryFeedback(.success, trigger: didSave)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .navigationDestination(isPresented: $viewModel.showHistory) {
                TransactionHistoryView(viewModel: viewModel.makeHistoryViewModel())
            }
        }
    }
}

extension EditBlockView {

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            GlassCircleButton(systemName: "chevron.left", label: "Back") { dismiss() }
        }
        .sharedBackgroundVisibility(.hidden)

        ToolbarItem(placement: .principal) {
            Text(viewModel.block.name.uppercased())
                .font(.system(size: 16, weight: .bold))
                .tracking(1)
        }
    }

    private var nameSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Block Name")
                .font(.system(size: 15))
                .foregroundStyle(.secondary)

            TextField("Name", text: $viewModel.newName)
                .font(.system(size: 20, weight: .medium))
                .padding(.horizontal, 16)
                .frame(height: 52)
                .secondaryBlock()
        }
    }

    private var currencyRow: some View {
        HStack {
            Text("Currency")
                .font(.system(size: 16))
                .foregroundStyle(.secondary)
            Spacer()
            Menu {
                Picker("Currency", selection: $viewModel.newCurrency) {
                    ForEach(Currency.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(viewModel.newCurrency.rawValue).font(.system(size: 16, weight: .semibold))
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .bold))
                }
                .foregroundStyle(.primary)
            }
            .tint(.primary)
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .secondaryBlock()
        .onChange(of: viewModel.newCurrency) { viewModel.updateExchangeRate() }
    }

    private var ratioSection: some View {
        VStack(spacing: 14) {
            Text("We apply our own ratio. If you want to change the currency, use our coefficient or write your own.")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Text("Write your ratio")
                .font(.system(size: 15, weight: .medium))

            HStack(spacing: 12) {
                ratioBox { Text("1 \(viewModel.block.currency)") }

                Rectangle()
                    .fill(Color.secondary.opacity(0.5))
                    .frame(width: 18, height: 1)

                ratioBox {
                    HStack(spacing: 4) {
                        TextField("Rate", text: $viewModel.exchangeRateString)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .fixedSize()
                            .onChange(of: viewModel.exchangeRateString) { _, newValue in
                                viewModel.exchangeRateString = newValue.filter { "0123456789.,".contains($0) }
                            }
                        Text(viewModel.newCurrency.rawValue)
                    }
                }
                .disabled(!viewModel.isCurrencyChanged)
            }
            .font(.system(size: 15, weight: .medium))
            .opacity(viewModel.isCurrencyChanged ? 1 : 0.45)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .glassCard(cornerRadius: 28)
    }

    private func ratioBox<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(.horizontal, 14)
            .frame(height: 40)
            .secondaryBlock(cornerRadius: 12)
    }

    private var transactionsHeader: some View {
        HStack {
            Text("Transactions")
                .font(.system(size: 15))
                .foregroundStyle(.secondary)
            Spacer()
            Button {
                viewModel.showHistory = true
            } label: {
                HStack(spacing: 2) {
                    Text("more")
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
                }
                .font(.system(size: 15))
                .foregroundStyle(.secondary)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func save() {
        guard viewModel.saveChanges() else { return }
        didSave = true
        dismiss()
    }
}
