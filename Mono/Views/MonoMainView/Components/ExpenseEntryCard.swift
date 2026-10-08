import SwiftUI

struct ExpenseEntryCard: View {
    @Binding var amountString: String
    @Binding var currency: Currency
    let selectedBlock: SpendingBlock?
    let blocks: [SpendingBlock]
    var amountFocused: FocusState<Bool>.Binding
    var onSelectBlock: (SpendingBlock) -> Void

    private var amountFontSize: CGFloat {
        let extra = max(amountString.count - 4, 0)
        return max(88 - CGFloat(extra) * 9, 44)
    }

    var body: some View {
        VStack(spacing: 0) {
            Text("Expense")
                .font(.system(size: 18, weight: .medium))
                .padding(.top, 20)
            
            Spacer()
            
            TextField("0", text: $amountString)
                .keyboardType(.decimalPad)
                .focused(amountFocused)
                .accessibilityLabel("Amount")
                .font(.system(size: amountFontSize, weight: .bold))
                .multilineTextAlignment(.center)
                .lineLimit(1)
                .padding(.horizontal, 20)
                .animation(.snappy(duration: 0.2), value: amountFontSize)
                .onChange(of: amountString) { _, newValue in
                    let cleaned = AmountInput.sanitized(newValue)
                    if cleaned != newValue { amountString = cleaned }
                }
            
            currencyPill
            
            Spacer()
            
            HStack {
                Text("BLOCK")
                    .font(.system(size: 16, weight: .semibold))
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
    
    private var currencyPill: some View {
        Menu {
            Picker("Currency", selection: $currency) {
                ForEach(Currency.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
        } label: {
            pillLabel(currency.rawValue, font: .system(size: 22, weight: .medium), tint: .secondary)
        }
        .simultaneousGesture(TapGesture().onEnded(dismissKeyboard))
    }
    
    private var blockPill: some View {
        Menu {
            ForEach(blocks) { block in
                Button(block.name) { onSelectBlock(block) }
            }
        } label: {
            pillLabel(selectedBlock?.name.uppercased() ?? "—", font: .system(size: 14, weight: .semibold), tint: .primary)
        }
        .simultaneousGesture(TapGesture().onEnded(dismissKeyboard))
    }
    
    /// Closes the keyboard as a menu opens, so the card relayouts behind the menu. Closing it after
    /// a menu pick made the pills trail the keyboard with the menu's slow morph-back animation.
    private func dismissKeyboard() {
        amountFocused.wrappedValue = false
    }
    
    private func pillLabel(_ text: String, font: Font, tint: Color) -> some View {
        HStack(spacing: 4) {
            Text(text).font(font)
            Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold))
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .secondaryBlock(cornerRadius: 14)
        // 44pt tap area around the ~30pt pill, same look.
        .padding(.vertical, 7)
        .contentShape(Rectangle())
    }
}
