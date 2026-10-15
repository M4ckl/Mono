import Testing
import Foundation
@testable import Mono

struct DecimalTests {

    @Test(arguments: [("1.005", "1.01"), ("1.004", "1"), ("0.0025", "0"), ("-1.005", "-1.01")])
    func roundsHalfAwayFromZeroToCents(input: String, expected: String) {
        #expect(dec(input).roundedToCents() == dec(expected))
    }

    @Test(arguments: [(0.1, "0.1"), (43.33, "43.33"), (2.37, "2.37"), (1e-5, "0")])
    func storedDoubleReadsShortestForm(value: Double, expected: String) {
        #expect(Decimal(storedDouble: value) == dec(expected))
    }
}
