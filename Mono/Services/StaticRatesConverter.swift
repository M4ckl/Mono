import Foundation

/// Hard-coded USD / EUR / PLN rates (spec §5.3). Unknown pairs fall back to 1.
nonisolated struct StaticRatesConverter: CurrencyConverter {
    private static let rates: [Currency: [Currency: Decimal]] = [
        .usd: [.eur: Decimal(92) / 100, .pln: 4],
        .eur: [.usd: Decimal(108) / 100, .pln: Decimal(430) / 100],
        .pln: [.usd: Decimal(25) / 100, .eur: Decimal(23) / 100]
    ]
    
    func rate(from source: Currency, to target: Currency) -> Decimal {
        guard source != target else { return 1 }
        return Self.rates[source]?[target] ?? 1
    }
}
