import Foundation

/// Typed exchange rates: digits and one separator, up to `ExchangeRates.maxFractionDigits` decimals.
nonisolated enum RateInput {
    static func sanitized(_ input: String) -> String {
        AmountInput.sanitized(input, maxIntegerDigits: 7, maxFractionDigits: ExchangeRates.maxFractionDigits)
    }

    /// `nil` for empty text or zero.
    static func parse(_ text: String) -> Decimal? {
        let normalized = text.replacingOccurrences(of: ",", with: ".")
        guard let value = Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX")), value > 0 else { return nil }
        return value
    }

    /// How a rate is shown in its field: up to 6 decimals, `.` separator, no grouping.
    static func text(_ rate: Decimal) -> String {
        rate.formatted(.number.precision(.fractionLength(0...ExchangeRates.maxFractionDigits)).grouping(.never)
            .locale(Locale(identifier: "en_US_POSIX")))
    }
}
