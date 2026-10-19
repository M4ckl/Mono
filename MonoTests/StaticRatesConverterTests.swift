import Testing
import Foundation
@testable import Mono

struct StaticRatesConverterTests {
    
    @Test(arguments: [
        (Currency.usd, Currency.eur, Decimal(92) / 100),
        (.eur, .usd, Decimal(108) / 100),
        (.usd, .pln, Decimal(4)),
        (.pln, .usd, Decimal(25) / 100),
        (.eur, .pln, Decimal(430) / 100),
        (.pln, .eur, Decimal(23) / 100),
        (.pln, .pln, Decimal(1)),
        (.usd, .jpy, Decimal(150)),
        (.gbp, .usd, Decimal(string: "1.26582278")!),
        (.jpy, .usd, Decimal(string: "0.00666667")!),
        (.pln, .uah, Decimal(string: "10.375")!)
    ])
    func rates(from: Currency, to: Currency, expected: Decimal) {
        #expect(StaticRatesConverter().rate(from: from, to: to) == expected)
    }

    @Test func everyPairHasAnAllowedRate() {
        let converter = StaticRatesConverter()
        for source in Currency.allCases {
            for target in Currency.allCases {
                #expect(ExchangeRate.allowed.contains(converter.rate(from: source, to: target)))
            }
        }
    }

    /// A currency missing from the table would silently convert 1:1.
    @Test func everyCurrencyHasARate() {
        for currency in Currency.allCases where currency != .usd {
            #expect(StaticRatesConverter().rate(from: .usd, to: currency) != 1, "\(currency.rawValue) has no rate")
        }
    }
}
