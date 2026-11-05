import SwiftUI

/// Settings → Currencies: every currency of the library, the 3–5 main ones checked, and the user's own rate for
/// each, given in the primary (first) currency. An empty rate uses the built-in one, shown as the placeholder.
/// Typed rates are drafts until SAVE RATES. Main currencies reorder by a long press and drag of the row itself.
struct CurrenciesSettingsView: View {
    @Bindable var viewModel: SettingsViewModel
    @FocusState private var focusedRate: Currency?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The main currency being dragged, how far it is from its current slot, and the measured row heights.
    @State private var dragged: Currency?
    @State private var dragOffset: CGFloat = 0
    /// Translation already turned into moves, so the row stays under the finger after each swap.
    @State private var consumedTranslation: CGFloat = 0
    @State private var rowHeights: [Currency: CGFloat] = [:]
    /// Resets on a drag the system cancels (no `onEnded`).
    @GestureState private var isPressing = false
    @State private var dragCount = 0
    /// Set from the long press until shortly after the drag: the row's checkmark button ignores the release.
    @State private var isReordering = false
    @State private var reorderEndTask: Task<Void, Never>?
    private let rowSpacing: CGFloat = 8

    var body: some View {
        SettingsSubpage(title: "CURRENCIES") {
            Group {
            SettingsCard(title: "Main currencies", detail: "Choose 3 to 5. Hold and drag to reorder: the one on top is your default.") {
                ForEach(viewModel.mainCurrencies, id: \.self) { currency in
                    mainRow(currency)
                }
            }
            SettingsCard(title: "Other currencies", detail: "Rates are in your default currency. Leave a rate empty to use the built-in one.") {
                ForEach(viewModel.allCurrencies.filter { !viewModel.isSelected($0) }, id: \.self) { currency in
                    row(currency)
                }
            }
            }
            // Inside the scroll view (preferences only flow up), so it holds the list still while a row is dragged.
            .preference(key: MenuSettlingKey.self, value: dragged != nil)
        }
        .safeAreaInset(edge: .bottom) {
            if viewModel.hasRateChanges {
                CapsuleButton(title: "SAVE RATES", staysSolidWhenDisabled: true) {
                    focusedRate = nil
                    withAnimation(.smooth(duration: 0.35)) { viewModel.saveRates() }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 10)
                .readableColumn(maxWidth: 560)
                .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.smooth(duration: 0.35), value: viewModel.hasRateChanges)
        .onAppear { viewModel.discardRateDrafts() }
        .onChange(of: isPressing) { _, pressing in
            if !pressing { endDrag() }
        }
        .sensoryFeedback(.selection, trigger: viewModel.mainCurrencies)
        .sensoryFeedback(.impact(weight: .medium), trigger: dragCount)
        .sensoryFeedback(.success, trigger: viewModel.exchangeRates)
    }

    private func row(_ currency: Currency) -> some View {
        CurrencyRateRow(viewModel: viewModel, currency: currency, focus: $focusedRate, isReordering: isReordering)
            .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.97)))
    }

    /// The row itself follows the finger (no system drag copy); the others slide into place as it passes them.
    private func mainRow(_ currency: Currency) -> some View {
        let isDragged = dragged == currency
        return row(currency)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { rowHeights[currency] = $0 }
            .scaleEffect(isDragged && !reduceMotion ? 1.03 : 1)
            .shadow(color: .black.opacity(isDragged ? 0.25 : 0), radius: 12, y: 6)
            .offset(y: isDragged ? dragOffset : 0)
            .zIndex(isDragged ? 1 : 0)
            .animation(.smooth(duration: 0.25), value: isDragged)
            .simultaneousGesture(reorderGesture(for: currency))
            // The drag's alternative for VoiceOver, Switch Control and Voice Control.
            .accessibilityAction(named: Text("Move up")) { move(currency, by: -1) }
            .accessibilityAction(named: Text("Move down")) { move(currency, by: 1) }
    }

    private func move(_ currency: Currency, by step: Int) {
        let order = viewModel.mainCurrencies
        guard let index = order.firstIndex(of: currency), order.indices.contains(index + step) else { return }
        withAnimation(.smooth(duration: 0.3)) { viewModel.moveMainCurrency(currency, to: order[index + step]) }
    }

    private func reorderGesture(for currency: Currency) -> some Gesture {
        LongPressGesture(minimumDuration: 0.4)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
            .updating($isPressing) { value, state, _ in
                if case .second(true, _) = value { state = true }
            }
            .onChanged { value in
                guard case let .second(true, drag) = value else { return }
                if dragged == nil {
                    reorderEndTask?.cancel()
                    isReordering = true
                    focusedRate = nil
                    consumedTranslation = 0
                    dragged = currency
                    dragCount += 1
                }
                guard dragged == currency, let drag else { return }
                dragOffset = drag.translation.height - consumedTranslation
                swapIfPassedNeighbour(currency)
            }
    }

    /// Past half a neighbour's height, the dragged row takes its slot.
    private func swapIfPassedNeighbour(_ currency: Currency) {
        let order = viewModel.mainCurrencies
        guard let index = order.firstIndex(of: currency) else { return }
        if dragOffset > 0, index + 1 < order.count {
            let neighbour = order[index + 1]
            let distance = (rowHeights[neighbour] ?? 0) + rowSpacing
            guard dragOffset > distance / 2 else { return }
            // Offset and slot change in one animation, so they cancel out and the row stays under the finger.
            withAnimation(.smooth(duration: 0.25)) {
                viewModel.moveMainCurrency(currency, to: neighbour)
                dragOffset -= distance
            }
            consumedTranslation += distance
        } else if dragOffset < 0, index > 0 {
            let neighbour = order[index - 1]
            let distance = (rowHeights[neighbour] ?? 0) + rowSpacing
            guard -dragOffset > distance / 2 else { return }
            withAnimation(.smooth(duration: 0.25)) {
                viewModel.moveMainCurrency(currency, to: neighbour)
                dragOffset += distance
            }
            consumedTranslation -= distance
        }
    }

    private func endDrag() {
        reorderEndTask?.cancel()
        reorderEndTask = Task {
            do { try await Task.sleep(for: .milliseconds(300)) } catch { return }
            isReordering = false
        }
        guard dragged != nil else { return }
        withAnimation(reduceMotion ? .smooth(duration: 0.25) : .spring(duration: 0.35, bounce: 0.15)) {
            dragged = nil
            dragOffset = 0
        }
        consumedTranslation = 0
    }
}

/// Code, name and the main-currency check on top; "1 USD = [rate] PLN" below (not for the default currency).
private struct CurrencyRateRow: View {
    let viewModel: SettingsViewModel
    let currency: Currency
    var focus: FocusState<Currency?>.Binding
    /// A long press or drag to reorder is under way: the release must not toggle the currency.
    let isReordering: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isPrimary: Bool { currency == viewModel.primaryCurrency }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            selectionButton
            if isPrimary {
                Text("Default currency. Every rate is given in it.")
                    .scaledFont(size: 13)
                    .foregroundStyle(.secondary)
            } else {
                rateField
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .padding(.bottom, isPrimary ? 6 : 4)
        .secondaryBlock()
    }

    private var selectionButton: some View {
        let isSelected = viewModel.isSelected(currency)
        let canToggle = viewModel.canToggle(currency)
        return Button {
            guard !isReordering else { return }
            withAnimation(.smooth(duration: 0.35)) { viewModel.toggle(currency) }
        } label: {
            HStack(spacing: 12) {
                Text(verbatim: currency.rawValue)
                    .scaledFont(size: 16, weight: .semibold)
                    .frame(minWidth: 44, alignment: .leading)
                Text(currency.name)
                    .scaledFont(size: 15)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .scaledFont(size: 22)
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .contentTransition(.symbolEffect(.replace))
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .opacity(canToggle ? 1 : 0.4)
        .disabled(!canToggle)
        .accessibilityLabel(isPrimary
            ? Text("\(currency.rawValue), \(Text(currency.name)), default currency")
            : Text("\(currency.rawValue), \(Text(currency.name))"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(canToggle ? Text(verbatim: "") : Text("Choose 3 to 5. They appear in every currency menu."))
    }

    /// One line; at accessibility text sizes the field gets a line of its own.
    @ViewBuilder
    private var rateField: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    rateCaption
                    Spacer()
                    resetButton
                }
                rateInput
            }
        } else {
            HStack(spacing: 8) {
                rateCaption
                rateInput
                Text(verbatim: viewModel.primaryCurrency.rawValue)
                    .scaledFont(size: 15, weight: .medium)
                    .foregroundStyle(.secondary)
                resetButton
            }
            .animation(.smooth(duration: 0.25), value: viewModel.rateText(for: currency).isEmpty)
        }
    }

    private var rateCaption: some View {
        Text(verbatim: dynamicTypeSize.isAccessibilitySize
             ? "1 \(currency.rawValue) = … \(viewModel.primaryCurrency.rawValue)"
             : "1 \(currency.rawValue) =")
            .scaledFont(size: 15, weight: .medium)
            .foregroundStyle(.secondary)
    }

    private var rateInput: some View {
        Group {
            // Sanitised in `editRate`; `SanitizedTextField` keeps the on-screen text in step with it.
            SanitizedTextField(verbatimPlaceholder: RateInput.text(viewModel.defaultRate(for: currency)), text: Binding(
                get: { viewModel.rateText(for: currency) },
                set: { viewModel.editRate($0, for: currency) }
            ))
            .keyboardType(.decimalPad)
            .focused(focus, equals: currency)
            .scaledFont(size: 16, weight: .semibold)
            .monospacedDigit()
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            // The page's own field look: a faint inset inside the gray row (it is already a secondary block).
            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityLabel(Text("Rate of \(currency.rawValue) in \(viewModel.primaryCurrency.rawValue)"))
        }
    }

    @ViewBuilder
    private var resetButton: some View {
            if !viewModel.rateText(for: currency).isEmpty {
                Button {
                    withAnimation(.smooth(duration: 0.25)) { viewModel.editRate("", for: currency) }
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .scaledFont(size: 14, weight: .bold)
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Use the built-in rate")
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.8)))
            }
    }
}
