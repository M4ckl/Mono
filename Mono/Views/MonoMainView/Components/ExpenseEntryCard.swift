import SwiftUI

struct ExpenseEntryCard: View {
    /// One focus value for both fields, so moving between them is a single change: the keyboard switches
    /// type instead of closing and reopening.
    enum Field: Hashable {
        case name, amount
    }

    @Binding var amountString: String
    @Binding var expenseName: String
    @Binding var currency: Currency
    let selectedBlock: SpendingBlock?
    let blocks: [SpendingBlock]
    var focus: FocusState<Field?>.Binding
    var onSelectBlock: (SpendingBlock) -> Void
    /// iPhone Duo outer display only: on other iPhones the keyboard would flip the layout and move the currency pill.
    var allowsCompact = false

    /// Roughly the full layout's natural height; scaled, so it follows Dynamic Type. When `allowsCompact`, the card
    /// goes compact when the height it is offered (not its own, which can't drop below its content) is smaller.
    @ScaledMetric private var fullHeight: CGFloat = 320

    private func amountFontSize(availableHeight: CGFloat?) -> CGFloat {
        let extra = max(amountString.count - 4, 0)
        let byDigits = max(88 - CGFloat(extra) * 9, 44)
        // Compact: the amount shrinks with the card so the pills stay on screen.
        guard let availableHeight else { return byDigits }
        let byHeight = max(88 * min(availableHeight / fullHeight, 1), 32)
        return min(byDigits, byHeight)
    }

    var body: some View {
        GeometryReader { proxy in
            let isShort = allowsCompact && proxy.size.height < fullHeight
            content(isShort: isShort, fontSize: amountFontSize(availableHeight: isShort ? proxy.size.height : nil))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Behind the fields, not around them, so a tap on a field never also runs this: an empty spot opens the
        // amount, or closes the keyboard when a field is focused (the decimal pad has no return key).
        .background {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture {
                    focus.wrappedValue = focus.wrappedValue == nil ? .amount : nil
                }
        }
        .glassCard()
    }

    private func content(isShort: Bool, fontSize: CGFloat) -> some View {
        VStack(spacing: 0) {
            nameField
                .padding(.top, isShort ? 12 : 20)
            
            Spacer()
            
            amountField(fontSize: fontSize)
            
            if !isShort {
                currencyPill
            }

            if let block = selectedBlock, block.currencyCode != currency {
                Text("Converted to \(block.currency) at fixed approximate rates")
                    .scaledFont(size: 12)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                    .transition(.opacity)
            }

            Spacer()
            
            bottomRow(isShort: isShort)
            .padding(.horizontal, 24)
            .padding(.bottom, isShort ? 8 : 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func bottomRow(isShort: Bool) -> some View {
        if isShort {
            // Stacks when the compact row doesn't fit (accessibility text sizes).
            ViewThatFits(in: .horizontal) {
                HStack {
                    currencyPill
                    Spacer()
                    blockLabel
                    blockPill
                }
                VStack(spacing: 4) {
                    currencyPill
                    HStack {
                        blockLabel
                        Spacer()
                        blockPill
                    }
                }
            }
        } else {
            HStack {
                blockLabel
                Spacer()
                blockPill
            }
        }
    }

    /// Hidden from VoiceOver: the Block menu already says "Block".
    private var blockLabel: some View {
        Text("BLOCK")
            .scaledFont(size: 16, weight: .semibold)
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
    }

    private func amountField(fontSize: CGFloat) -> some View {
        SanitizedTextField("0", text: $amountString)
            .keyboardType(.decimalPad)
            .focused(focus, equals: .amount)
            .accessibilityLabel("Amount")
            .accessibilityIdentifier("amountField")
            // Not Dynamic Type: this is already display-sized and shrinks with the digit count.
            .font(.system(size: fontSize, weight: .bold))
            .multilineTextAlignment(.center)
            .lineLimit(1)
            .padding(.horizontal, 20)
            .animation(.snappy(duration: 0.2), value: fontSize)
    }

    private var nameField: some View {
        SanitizedTextField("Expense", text: $expenseName)
            .focused(focus, equals: .name)
            .scaledFont(size: 18, weight: .medium)
            .multilineTextAlignment(.center)
            .lineLimit(1)
            .submitLabel(.done)
            .textInputAutocapitalization(.sentences)
            .padding(.horizontal, 24)
            .accessibilityLabel("Expense name")
            .accessibilityIdentifier("expenseNameField")
    }

    private var currencyPill: some View {
        CurrencyPicker(selection: $currency) {
            pillLabel($0.rawValue, size: 22, weight: .medium, tint: .secondary)
        }
        .simultaneousGesture(keyboardDismissOnTouch)
    }
    
    private var blockPill: some View {
        Menu {
            ForEach(blocks) { block in
                Button(block.name) { onSelectBlock(block) }
            }
        } label: {
            pillLabel(selectedBlock?.name.uppercased() ?? "—", size: 14, weight: .semibold, tint: .primary)
        }
        .accessibilityLabel("Block")
        .accessibilityValue(Text(verbatim: selectedBlock?.name ?? ""))
        .simultaneousGesture(keyboardDismissOnTouch)
    }
    
    /// Closes the keyboard on touch-down, before the menu opens (a `TapGesture` never ends: the menu takes
    /// the touch). Covered by `ExpenseEntryUITests`.
    private var keyboardDismissOnTouch: some Gesture {
        DragGesture(minimumDistance: 0).onChanged { _ in
            if focus.wrappedValue != nil { focus.wrappedValue = nil }
        }
    }
    
    private func pillLabel(_ text: String, size: CGFloat, weight: Font.Weight, tint: Color) -> some View {
        HStack(spacing: 4) {
            Text(verbatim: text).scaledFont(size: size, weight: weight).lineLimit(1)
            Image(systemName: "chevron.down").scaledFont(size: 10, weight: .bold)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .secondaryBlock(cornerRadius: 14)
        .padding(.vertical, 7)
        .contentShape(Rectangle())
    }
}
