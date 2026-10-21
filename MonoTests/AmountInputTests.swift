import Testing
import Foundation
@testable import Mono

struct AmountInputTests {

    @Test(arguments: [
        ("", ""),
        ("0", "0"),
        ("05", "5"),
        ("000", "0"),
        (",5", "0,5"),
        ("0,5", "0,5"),
        ("12.345", "12.34"),
        ("1,2,3", "1,23"),
        ("1.2,3", "1.23"),
        ("12a3", "123"),
        ("1234567890", "123456789"),
        (".", "0."),
        ("-5", "5"),
        ("٣٤", ""),
        ("1.", "1."),
        ("0.00", "0.00"),
        ("007.50", "7.50"),
        ("123456789.999", "123456789.99"),
        ("12345678901.5", "123456789.5")
    ])
    func sanitized(input: String, expected: String) {
        #expect(AmountInput.sanitized(input) == expected)
    }
}
