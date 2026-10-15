import Foundation

nonisolated extension Decimal {
    /// Rounds half away from zero to 2 fractional digits (1.005 → 1.01).
    func roundedToCents() -> Decimal {
        rounded(scale: 2)
    }

    /// Rounds half away from zero to `scale` fractional digits.
    func rounded(scale: Int) -> Decimal {
        var value = self
        var result = Decimal()
        NSDecimalRound(&result, &value, scale, .plain)
        return result
    }

    /// How amounts are shown on cards and in Trends: up to 2 decimals (12, 12.5, 12.34).
    var amountText: String {
        formatted(.number.precision(.fractionLength(0...2)))
    }

    /// Always 2 decimals, for transaction rows.
    var centsText: String {
        formatted(.number.precision(.fractionLength(2)))
    }

    /// For drawing and other non-money math only.
    var doubleValue: Double {
        NSDecimalNumber(decimal: self).doubleValue
    }

    /// A cents value stored as `Double` (V1), read through its shortest text form so 0.1 stays 0.1.
    init(storedDouble value: Double) {
        let parsed = Decimal(string: String(value), locale: Locale(identifier: "en_US_POSIX")) ?? Decimal(value)
        self = parsed.roundedToCents()
    }
}
