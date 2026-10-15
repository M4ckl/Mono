import SwiftUI

struct MonthYearPickerSheet: View {
    let viewModel: TrendsViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 0) {
                Picker("Month", selection: monthBinding) {
                    ForEach(1...12, id: \.self) { Text(verbatim: viewModel.monthName($0)).tag($0) }
                }
                Picker("Year", selection: yearBinding) {
                    ForEach(viewModel.years, id: \.self) { Text(verbatim: String($0)).tag($0) }
                }
                .frame(width: 120)
            }
            .pickerStyle(.wheel)

            CapsuleButton(title: "DONE") { dismiss() }
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 10)
        .monoSheetBackground()
    }

    private var monthBinding: Binding<Int> {
        Binding(get: { viewModel.month }, set: { viewModel.select(month: $0, year: viewModel.year) })
    }

    private var yearBinding: Binding<Int> {
        Binding(get: { viewModel.year }, set: { viewModel.select(month: viewModel.month, year: $0) })
    }
}
