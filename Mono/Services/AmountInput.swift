import Foundation

nonisolated enum AmountInput {
    static let maxIntegerDigits = 9
    static let maxFractionDigits = 2

    /// Digits plus at most one separator (the first `,` or `.`), without leading zeros, trimmed to the digit limits.
    static func sanitized(
        _ input: String,
        maxIntegerDigits: Int = Self.maxIntegerDigits,
        maxFractionDigits: Int = Self.maxFractionDigits
    ) -> String {
        var integer = ""
        var fraction = ""
        var separator: Character?

        for char in input {
            if char.isASCII, char.isNumber {
                if separator == nil {
                    integer.append(char)
                } else {
                    fraction.append(char)
                }
            } else if (char == "," || char == "."), separator == nil {
                separator = char
            }
        }

        while integer.count > 1, integer.hasPrefix("0") {
            integer.removeFirst()
        }
        if separator != nil, integer.isEmpty {
            integer = "0"
        }

        integer = String(integer.prefix(maxIntegerDigits))
        fraction = String(fraction.prefix(maxFractionDigits))

        guard let separator else { return integer }
        return integer + String(separator) + fraction
    }
}
