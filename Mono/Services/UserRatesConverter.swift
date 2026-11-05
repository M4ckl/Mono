import Foundation
import Synchronization

/// The static rates with the user's own (`ExchangeRates`) on top. Read from any thread (the widget snapshot is
/// built in the background); Settings swaps the rates with `update(_:)`.
nonisolated final class UserRatesConverter: CurrencyConverter {
    private let fallback: any CurrencyConverter
    private let state: Mutex<ExchangeRates>

    init(rates: ExchangeRates, fallback: any CurrencyConverter = StaticRatesConverter()) {
        self.fallback = fallback
        self.state = Mutex(rates)
    }

    var rates: ExchangeRates { state.withLock { $0 } }

    func update(_ rates: ExchangeRates) {
        state.withLock { $0 = rates }
    }

    /// An immutable copy of the current rates, for a build that must use one set throughout.
    var frozen: any CurrencyConverter {
        FrozenRates(rates: rates, fallback: fallback)
    }

    func rate(from source: Currency, to target: Currency) -> Decimal {
        rates.rate(from: source, to: target, fallback: fallback)
    }
}

private nonisolated struct FrozenRates: CurrencyConverter {
    let rates: ExchangeRates
    let fallback: any CurrencyConverter

    func rate(from source: Currency, to target: Currency) -> Decimal {
        rates.rate(from: source, to: target, fallback: fallback)
    }
}
