import SwiftUI

struct EditBlockView: View {
    @Environment(\.dismiss) private var dismiss
    /// Pushed onto the Blocks pane's stack in two-pane mode; a full-screen cover with its own stack otherwise.
    @Environment(\.presentsInPane) private var presentsInPane
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var viewModel: EditBlockViewModel
    @State private var showConvertConfirmation = false
    /// iPhone Duo's vertical bar shows only system buttons.
    @State private var isToolbarVertical = false
    /// The parent plays the success haptic: this screen is dismissing by then.
    private let onSaved: () -> Void

    init(viewModel: EditBlockViewModel, onSaved: @escaping () -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.onSaved = onSaved
    }

    var body: some View {
        if presentsInPane {
            // Its own Back button closes it; the system one would duplicate it.
            content
                .navigationBarBackButtonHidden(true)
                // The system edge swipe goes with the hidden back button.
                .onHorizontalSwipe(right: close)
        } else {
            NavigationStack { content }
        }
    }

    private var content: some View {
        ScrollView {
            VStack(spacing: 12) {
                nameSection.padding(.top, 10)
                currencyRow
                ratioSection
                transactionsHeader.padding(.top, 10)

                RecentTransactionsList(viewModel: viewModel.history)
            }
            .padding(.horizontal, 20)
            .errorAlert(viewModel.showHistory ? .constant(nil) : Bindable(viewModel.history).errorMessage)
        }
        .scrollDismissesKeyboard(.interactively)
        .scrollIndicators(.hidden)
        .background(Color.monoBackground.ignoresSafeArea())
        .contentMargins(.bottom, 20, for: .scrollContent)
        .safeAreaInset(edge: .bottom) {
            if viewModel.hasChanges {
                // Solid even when disabled (empty name): a dimmed fill let the list show through.
                CapsuleButton(title: "SAVE CHANGES", isEnabled: viewModel.isValid, staysSolidWhenDisabled: true, action: requestSave)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 10)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: viewModel.isCurrencyChanged)
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: viewModel.hasChanges)
        .errorAlert($viewModel.errorMessage)
        .alert("Convert All Transactions?", isPresented: $showConvertConfirmation) {
            Button("Cancel", role: .cancel) { }
            Button("Convert", role: .destructive, action: save)
        } message: {
            Text("Every past amount in this block will be multiplied by \(viewModel.exchangeRateString) and shown in \(viewModel.newCurrency.rawValue). This can't be undone.")
        }
        .navigationTitle(Text(verbatim: viewModel.block.name.uppercased()))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        .readsVerticalToolbar($isToolbarVertical)
        .navigationDestination(isPresented: $viewModel.showHistory) {
            TransactionHistoryView(viewModel: viewModel.history)
        }
    }
}

extension EditBlockView {

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        TopBarButton(
            "Back",
            systemImage: "chevron.left",
            placement: .cancellationAction,
            usesSystemStyle: isToolbarVertical || presentsInPane,
            action: close
        )

        ToolbarItem(placement: .principal) {
            ScreenTitle(verbatim: viewModel.block.name.uppercased())
        }
    }

    private var nameSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Block Name")
                .scaledFont(size: 15)
                .foregroundStyle(.secondary)

            SanitizedTextField("Name", text: $viewModel.newName)
                .scaledFont(size: 20, weight: .medium)
                .padding(.horizontal, 16)
                .frame(minHeight: 52)
                .secondaryBlock()
        }
    }

    private var currencyRow: some View {
        HStack {
            Text("Currency")
                .scaledFont(size: 16)
                .foregroundStyle(.secondary)
            Spacer()
            CurrencyPicker(selection: $viewModel.newCurrency, size: 16)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 52)
        .secondaryBlock()
    }

    private var ratioSection: some View {
        VStack(spacing: 14) {
            Text("Mono uses fixed approximate rates, not live market rates. Use our coefficient or write your own.")
                .scaledFont(size: 13)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Text("Write your ratio")
                .scaledFont(size: 15, weight: .medium)

            // Stacks when the row doesn't fit (accessibility text sizes).
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    ratioFrom
                    Rectangle()
                        .fill(Color.secondary.opacity(0.5))
                        .frame(width: 18, height: 1)
                    ratioTo
                }
                VStack(spacing: 12) {
                    ratioFrom
                    ratioTo
                }
            }
            .scaledFont(size: 15, weight: .medium)
            .opacity(viewModel.isCurrencyChanged ? 1 : 0.45)

            if viewModel.isCurrencyChanged, viewModel.parsedRate == nil {
                Text("Enter a rate between \(ExchangeRate.allowed.lowerBound.formatted()) and \(ExchangeRate.allowed.upperBound.formatted())")
                    .scaledFont(size: 13)
                    .foregroundStyle(.red)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .glassCard(cornerRadius: 28)
    }

    private var ratioFrom: some View {
        ratioBox { Text(verbatim: "1 \(viewModel.currentCurrencyLabel)") }
    }

    private var ratioTo: some View {
        ratioBox {
            HStack(spacing: 4) {
                SanitizedTextField("Rate", text: $viewModel.exchangeRateString)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .fixedSize()
                Text(verbatim: viewModel.newCurrency.rawValue)
            }
        }
        .disabled(!viewModel.isCurrencyChanged)
    }

    private func ratioBox<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(.horizontal, 14)
            .frame(minHeight: 40)
            .secondaryBlock(cornerRadius: 12)
    }

    private var transactionsHeader: some View {
        HStack {
            Text("Transactions")
                .scaledFont(size: 15)
                .foregroundStyle(.secondary)
            Spacer()
            Button {
                viewModel.openHistory()
            } label: {
                HStack(spacing: 2) {
                    Text("more")
                    Image(systemName: "chevron.right").scaledFont(size: 12, weight: .semibold)
                }
                .scaledFont(size: 15)
                .foregroundStyle(.secondary)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("More transactions")
        }
    }

    /// A currency change rewrites history, so it asks first (spec §9).
    private func requestSave() {
        if viewModel.isCurrencyChanged {
            showConvertConfirmation = true
        } else {
            save()
        }
    }

    private func save() {
        guard viewModel.saveChanges() else { return }
        onSaved()
        close()
    }

    private func close() {
        dismiss()
    }
}
