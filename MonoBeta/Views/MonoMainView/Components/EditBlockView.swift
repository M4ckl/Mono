import SwiftUI
import SwiftData

struct EditBlockView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) private var colorScheme
    
    @State private var viewModel: EditBlockViewModel
    
    init(block: SpendingBlock) {
        _viewModel = State(initialValue: EditBlockViewModel(block: block))
    }
    
    private var accentColor: Color {
        colorScheme == .dark ? .white : .black
    }
    
    private var buttonTextColor: Color {
        if !viewModel.isValid { return .gray }
        return colorScheme == .dark ? .black : .white
    }
    
    private var buttonBgColor: Color {
        if !viewModel.isValid { return Color.secondary.opacity(0.2) }
        return accentColor
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(uiColor: .systemBackground).ignoresSafeArea()
                
                VStack(spacing: 25) {
                    nameSection
                    currencySection
                    
                    if viewModel.isCurrencyChanged {
                        exchangeRateSection
                    }
                    
                    Spacer()
                    saveButton
                }
                .padding(20)
                .animation(.spring(response: 0.4, dampingFraction: 0.8), value: viewModel.newCurrency)
            }
            .navigationTitle("Edit Block")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }.foregroundColor(.gray)
                }
            }
        }
    }
}

extension EditBlockView {
    
    private var nameSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("BLOCK NAME")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.gray)
                .tracking(2)
                .padding(.horizontal, 5)
            
            TextField("Name", text: $viewModel.newName)
                .font(.system(size: 18, weight: .regular))
                .padding()
                .background(colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.05))
                .cornerRadius(20)
                .foregroundColor(.primary)
        }
    }
    
    private var currencySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("CURRENCY")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.gray)
                .tracking(2)
                .padding(.horizontal, 5)
            
            Picker("Currency", selection: $viewModel.newCurrency) {
                ForEach(Currency.allCases, id: \.self) { curr in
                    Text(curr.rawValue).tag(curr)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: viewModel.newCurrency) { _, _ in
                viewModel.updateExchangeRate()
            }
        }
    }
    
    private var exchangeRateSection: some View {
        VStack(alignment: .leading, spacing: 15) {
            Divider().background(Color.secondary.opacity(0.2)).padding(.vertical, 10)
            
            Text("EXCHANGE RATE")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(accentColor)
                .tracking(2)
                .padding(.horizontal, 5)
            
            HStack {
                Text("1 \(viewModel.block.currency) = ")
                    .foregroundColor(.gray)
                    .font(.system(size: 16, weight: .medium))
                
                TextField("Rate", text: $viewModel.exchangeRateString)
                    .keyboardType(.decimalPad)
                    .padding(.vertical, 12)
                    .padding(.horizontal, 15)
                    .background(colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.05))
                    .cornerRadius(12)
                    .foregroundColor(accentColor)
                    .multilineTextAlignment(.center)
                    .onChange(of: viewModel.exchangeRateString) { _, newValue in
                        viewModel.exchangeRateString = newValue.filter { "0123456789.,".contains($0) }
                    }
                
                Text(viewModel.newCurrency.rawValue)
                    .foregroundColor(.primary)
                    .font(.system(size: 16, weight: .bold))
            }
            
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "info.circle.fill")
                    .foregroundColor(.gray)
                Text("Changing the currency will convert all past transactions in this block using this coefficient. We use approximate rates, feel free to adjust it manually.")
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
                    .lineSpacing(3)
            }
            .padding(.top, 5)
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
    
    private var saveButton: some View {
        Button(action: {
            viewModel.saveChanges()
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)
            dismiss()
        }) {
            Text("Save Changes")
                .font(.headline)
                .foregroundColor(buttonTextColor)
                .frame(maxWidth: .infinity)
                .frame(height: 55)
                .background(buttonBgColor)
                .cornerRadius(30)
        }
        .disabled(!viewModel.isValid)
        .animation(.easeInOut(duration: 0.2), value: viewModel.isValid)
    }
}
