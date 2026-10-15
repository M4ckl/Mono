import Foundation

/// Hard-coded rates (spec §5.3). USD / EUR / PLN pairs are fixed; every other pair goes through USD.
nonisolated struct StaticRatesConverter: CurrencyConverter {
    private static let directRates: [Currency: [Currency: Decimal]] = [
        .usd: [.eur: Decimal(92) / 100, .pln: 4],
        .eur: [.usd: Decimal(108) / 100, .pln: Decimal(430) / 100],
        .pln: [.usd: Decimal(25) / 100, .eur: Decimal(23) / 100]
    ]

    /// Units of each currency per 1 USD.
    private static let perUSD: [Currency: Decimal] = [
        .usd: 1,
        .eur: Decimal(92) / 100,
        .pln: 4,
        .gbp: Decimal(79) / 100,
        .uah: Decimal(4150) / 100,
        .jpy: 150,
        .chf: Decimal(88) / 100,
        .aud: Decimal(152) / 100,
        .rub: 92,
        .byn: Decimal(327) / 100,
        .inr: Decimal(8350) / 100,
        .cny: Decimal(725) / 100
    ]

    func rate(from source: Currency, to target: Currency) -> Decimal {
        guard source != target else { return 1 }
        if let direct = Self.directRates[source]?[target] { return direct }
        guard let from = Self.perUSD[source], let to = Self.perUSD[target], from > 0 else { return 1 }
        return (to / from).rounded(scale: 4)
    }
}
