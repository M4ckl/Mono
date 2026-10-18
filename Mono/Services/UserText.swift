import Foundation

/// Cleans user-typed names so they always show as what they look like.
nonisolated enum UserText {
    /// Every character may carry this many scalars (emoji sequences need up to ~8); stacked combining marks
    /// beyond that can't turn a short name into kilobytes of text.
    private static let scalarsPerCharacter = 8

    /// Line breaks become spaces; invisible control and format characters (bidi overrides, zero-width
    /// spaces) are dropped. The zero-width joiner / non-joiner (emoji, Indic and Persian text) and tag characters
    /// (flags) stay.
    static func cleaned(_ raw: String) -> String {
        var scalars = String.UnicodeScalarView()
        for scalar in raw.unicodeScalars {
            if scalar.properties.isWhitespace && scalar.properties.generalCategory != .spaceSeparator {
                scalars.append(" ")
                continue
            }
            switch scalar.properties.generalCategory {
            case .control:
                continue
            case .format where scalar.value != 0x200C && scalar.value != 0x200D && !(0xE0020...0xE007F).contains(scalar.value):
                continue
            default:
                scalars.append(scalar)
            }
        }
        return String(scalars)
    }

    /// `cleaned`, then at most `maxLength` characters and `maxLength × 8` scalars.
    static func limited(_ raw: String, to maxLength: Int) -> String {
        var result = ""
        var scalarCount = 0
        for character in cleaned(raw).prefix(maxLength) {
            scalarCount += character.unicodeScalars.count
            guard scalarCount <= maxLength * scalarsPerCharacter else { break }
            result.append(character)
        }
        return result
    }
}
