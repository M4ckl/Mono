import SwiftUI

/// Menu over the main currencies chosen in Settings, plus the current selection if it isn't one of them.
/// The default label is the code with a chevron; pass `label` for another look.
struct CurrencyPicker<Label: View>: View {
    @Binding var selection: Currency
    @ViewBuilder let label: (Currency) -> Label

    @AppStorage(AppStorageKeys.mainCurrencies) private var mainCurrenciesRaw: String?

    private var options: [Currency] {
        let main = MainCurrencies.decode(mainCurrenciesRaw)
        return main.contains(selection) ? main : [selection] + main
    }

    var body: some View {
        Menu {
            Picker("Currency", selection: $selection) {
                ForEach(options, id: \.self) { Text(verbatim: $0.rawValue).tag($0) }
            }
        } label: {
            label(selection)
        }
        .tint(.primary)
        .accessibilityLabel("Currency")
        .accessibilityValue(Text(verbatim: selection.rawValue))
    }
}

extension CurrencyPicker where Label == CurrencyMenuLabel {
    init(selection: Binding<Currency>, size: CGFloat) {
        self.init(selection: selection) { CurrencyMenuLabel(currency: $0, size: size) }
    }
}

/// Code + chevron, the label of form-style currency menus.
struct CurrencyMenuLabel: View {
    let currency: Currency
    let size: CGFloat

    var body: some View {
        HStack(spacing: 4) {
            Text(verbatim: currency.rawValue).scaledFont(size: size, weight: .semibold)
            Image(systemName: "chevron.down").scaledFont(size: 11, weight: .bold)
        }
        .foregroundStyle(.primary)
        .frame(minWidth: 44, minHeight: 44)
        .contentShape(.rect)
    }
}
