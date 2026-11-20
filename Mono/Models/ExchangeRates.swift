import Foundation

/// The user's own exchange rates (Settings → Currencies). Each rate is how many units of `base` one unit of the
/// currency is worth; a currency without one uses the static rates. `base` is the primary main currency when the
/// rates were last edited, so changing the primary keeps every rate's value.
nonisolated struct ExchangeRates: Equatable, Sendable {
    var base: Currency
    var rates: [Currency: Decimal] = [:]

    static let maxFractionDigits = 6

    /// One unit of `currency` in `base`.
    func value(of currency: Currency, fallback: any CurrencyConverter) -> Decimal {
        if currency == base { return 1 }
        return rates[currency] ?? fallback.rate(from: currency, to: base)
    }

    /// One unit of `currency` in `target`. Only pairs with a user rate leave the static rates.
    func rate(from currency: Currency, to target: Currency, fallback: any CurrencyConverter) -> Decimal {
        guard currency != target else { return 1 }
        guard rates[currency] != nil || rates[target] != nil else { return fallback.rate(from: currency, to: target) }
        let targetValue = value(of: target, fallback: fallback)
        // Never a guessed 1: an unusable rate falls back to the built-in one.
        guard targetValue > 0 else { return fallback.rate(from: currency, to: target) }
        return (value(of: currency, fallback: fallback) / targetValue).rounded(scale: 8)
    }

    /// The same rates given in `newBase`.
    func rebased(to newBase: Currency, fallback: any CurrencyConverter) -> ExchangeRates {
        guard newBase != base else { return self }
        var result = ExchangeRates(base: newBase)
        for currency in rates.keys where currency != newBase {
            result.rates[currency] = rate(from: currency, to: newBase, fallback: fallback)
        }
        // The old base is the inverse of the new base's effective value in the old one; the static pair isn't
        // self-consistent and would make the other user rates drift.
        let newBaseValue = value(of: newBase, fallback: fallback)
        if !rates.isEmpty, newBaseValue > 0 {
            result.rates[base] = (1 / newBaseValue).rounded(scale: 8)
        }
        return result
    }

    /// Sets (or with `nil` removes) the rate of `currency` in `base`, rebasing the others to it first.
    func setting(_ rate: Decimal?, for currency: Currency, in base: Currency, fallback: any CurrencyConverter) -> ExchangeRates {
        var result = rebased(to: base, fallback: fallback)
        guard currency != base else { return result }
        if let rounded = rate?.rounded(scale: Self.maxFractionDigits), rounded > 0 {
            result.rates[currency] = rounded
        } else {
            result.rates[currency] = nil
        }
        return result
    }

    // MARK: Storage: "PLN|USD=4.1,EUR=4.35"

    var storageValue: String {
        let pairs = Currency.allCases.compactMap { currency in
            rates[currency].map { "\(currency.rawValue)=\(NSDecimalNumber(decimal: $0).stringValue)" }
        }
        return base.rawValue + "|" + pairs.joined(separator: ",")
    }

    init(base: Currency, rates: [Currency: Decimal] = [:]) {
        self.base = base
        self.rates = rates
    }

    /// Unknown codes and non-positive rates are dropped; a missing or unreadable value has no rates.
    init(storageValue: String?, defaultBase: Currency) {
        let parts = (storageValue ?? "").split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false)
        base = parts.first.flatMap { Currency(rawValue: String($0)) } ?? defaultBase
        guard parts.count == 2 else { return }
        let posix = Locale(identifier: "en_US_POSIX")
        for pair in parts[1].split(separator: ",") {
            let sides = pair.split(separator: "=")
            guard sides.count == 2, let currency = Currency(rawValue: String(sides[0])), currency != base,
                  let rate = Decimal(string: String(sides[1]), locale: posix), rate > 0 else { continue }
            rates[currency] = rate
        }
    }
}
