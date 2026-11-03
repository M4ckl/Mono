import SwiftUI

/// The wheels edit a draft; Trends only moves to the chosen month on DONE (a swipe-down discards it).
struct MonthYearPickerSheet: View {
    let viewModel: TrendsViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.paneClose) private var paneClose
    @Environment(\.locale) private var locale
    @State private var month: Int
    @State private var year: Int

    init(viewModel: TrendsViewModel) {
        self.viewModel = viewModel
        _month = State(initialValue: viewModel.month)
        _year = State(initialValue: viewModel.year)
    }

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 0) {
                Picker("Month", selection: $month) {
                    ForEach(1...12, id: \.self) { Text(verbatim: viewModel.monthName($0, locale: locale)).tag($0) }
                }
                Picker("Year", selection: $year) {
                    ForEach(viewModel.years, id: \.self) { Text(verbatim: String($0)).tag($0) }
                }
                .frame(width: 120)
            }
            .pickerStyle(.wheel)

            CapsuleButton(title: "DONE") {
                viewModel.select(month: month, year: year)
                if let paneClose { paneClose() } else { dismiss() }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, paneClose == nil ? 24 : 0)
        .padding(.bottom, 10)
        .monoSheetBackground()
    }
}
