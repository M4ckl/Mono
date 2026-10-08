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
        (.pln, .pln, Decimal(1))
    ])
    func rates(from: Currency, to: Currency, expected: Decimal) {
        #expect(StaticRatesConverter().rate(from: from, to: to) == expected)
    }
}
