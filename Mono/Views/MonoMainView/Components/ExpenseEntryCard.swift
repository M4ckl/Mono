import SwiftUI

struct ExpenseEntryCard: View {
    @Binding var amountString: String
    @Binding var expenseName: String
    @Binding var currency: Currency
    let selectedBlock: SpendingBlock?
    let blocks: [SpendingBlock]
    var amountFocused: FocusState<Bool>.Binding
    var onSelectBlock: (SpendingBlock) -> Void

    @FocusState private var isNameFocused: Bool

    private var amountFontSize: CGFloat {
        let extra = max(amountString.count - 4, 0)
        return max(88 - CGFloat(extra) * 9, 44)
    }

    var body: some View {
        VStack(spacing: 0) {
            nameField
                .padding(.top, 20)
            
            Spacer()
            
            SanitizedTextField("0", text: $amountString)
                .keyboardType(.decimalPad)
                .focused(amountFocused)
                .accessibilityLabel("Amount")
                // Not Dynamic Type: this is already display-sized and shrinks with the digit count.
                .font(.system(size: amountFontSize, weight: .bold))
                .multilineTextAlignment(.center)
                .lineLimit(1)
                .padding(.horizontal, 20)
                .animation(.snappy(duration: 0.2), value: amountFontSize)
            
            currencyPill

            if let block = selectedBlock, block.currencyCode != currency {
                Text("Converted to \(block.currency) at fixed approximate rates")
                    .scaledFont(size: 12)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                    .transition(.opacity)
            }

            Spacer()
            
            HStack {
                Text("BLOCK")
                    .scaledFont(size: 16, weight: .semibold)
                    .foregroundStyle(.secondary)
                Spacer()
                blockPill
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { amountFocused.wrappedValue = true }
        .glassCard()
    }
    
    private var nameField: some View {
        SanitizedTextField("Expense", text: $expenseName)
            .focused($isNameFocused)
            .scaledFont(size: 18, weight: .medium)
            .multilineTextAlignment(.center)
            .lineLimit(1)
            .submitLabel(.done)
            .textInputAutocapitalization(.sentences)
            .padding(.horizontal, 24)
            .accessibilityLabel("Expense name")
            .onChange(of: amountFocused.wrappedValue) { _, focused in
                if focused { isNameFocused = false }
            }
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
            if amountFocused.wrappedValue { amountFocused.wrappedValue = false }
            if isNameFocused { isNameFocused = false }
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
