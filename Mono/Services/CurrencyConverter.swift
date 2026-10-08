import Foundation

/// Exchange-rate source, so a live or user-defined source can replace the static one.
nonisolated protocol CurrencyConverter: Sendable {
    func rate(from source: Currency, to target: Currency) -> Decimal
}
