import Testing
import Foundation
@testable import Mono

struct ExchangeRatesTests {
    private let fallback = StaticRatesConverter()

    @Test func withoutUserRatesMatchesTheStaticRates() {
        let rates = ExchangeRates(base: .pln)
        #expect(rates.rate(from: .usd, to: .eur, fallback: fallback) == fallback.rate(from: .usd, to: .eur))
    }

    @Test func userRateIsUsedBothWays() {
        let rates = ExchangeRates(base: .pln, rates: [.usd: 5])
        #expect(rates.rate(from: .usd, to: .pln, fallback: fallback) == 5)
        #expect(rates.rate(from: .pln, to: .usd, fallback: fallback) == Decimal(string: "0.2"))
    }

    @Test func rebasingKeepsTheValue() {
        let rates = ExchangeRates(base: .pln, rates: [.usd: 5])
        let rebased = rates.rebased(to: .eur, fallback: fallback)
        let eurInPLN = fallback.rate(from: .eur, to: .pln)
        #expect(rebased.base == .eur)
        #expect(rebased.rates[.usd] == (5 / eurInPLN).rounded(scale: 8))
    }

    @Test func storageRoundTrips() {
        let rates = ExchangeRates(base: .eur, rates: [.usd: Decimal(string: "0.93")!, .gbp: Decimal(string: "1.17")!])
        #expect(ExchangeRates(storageValue: rates.storageValue, defaultBase: .pln) == rates)
    }

    @Test(arguments: [nil, "", "XXX|USD=abc", "PLN|USD=-1,ZZZ=2"])
    func unreadableStorageHasNoRates(raw: String?) {
        #expect(ExchangeRates(storageValue: raw, defaultBase: .pln).rates.isEmpty)
    }

    @Test func converterFollowsUpdates() {
        let converter = UserRatesConverter(rates: ExchangeRates(base: .pln))
        converter.update(ExchangeRates(base: .pln, rates: [.usd: 5]))
        #expect(converter.rate(from: .usd, to: .pln) == 5)
    }
}

struct ExchangeRatesRebaseTests {
    private let fallback = StaticRatesConverter()

    @Test func newDefaultWithAUserRateKeepsTheOldDefaultsRate() {
        let rates = ExchangeRates(base: .pln, rates: [.usd: 4])

        let edited = rates.setting(Decimal(string: "0.9"), for: .eur, in: .usd, fallback: fallback)

        #expect(edited.rate(from: .pln, to: .usd, fallback: fallback) == Decimal(string: "0.25"))
        #expect(edited.rates[.eur] == Decimal(string: "0.9"))
    }

    @Test func rebasingStoresTheOldBaseAsTheInverseSoThirdRatesDoNotDrift() {
        let rates = ExchangeRates(base: .pln, rates: [.usd: 5])
        let rebased = rates.rebased(to: .eur, fallback: fallback)
        let eurInPLN = fallback.rate(from: .eur, to: .pln)
        #expect(rebased.rates[.pln] == (1 / eurInPLN).rounded(scale: 8))
        // USD against PLN is unchanged by the switch.
        let usdInPLN = rebased.rate(from: .usd, to: .pln, fallback: fallback)
        #expect(abs(usdInPLN - 5) < dec("0.0001"))
    }
}
