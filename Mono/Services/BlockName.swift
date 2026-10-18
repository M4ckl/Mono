import Foundation

/// The one rule for block names (spec §5.1): cleaned (`UserText`), trimmed, at most `maxLength` characters, never empty.
nonisolated enum BlockName {
    static let maxLength = 40

    static func limited(_ raw: String) -> String {
        UserText.limited(raw, to: maxLength)
    }

    static func normalized(_ raw: String) -> String? {
        let trimmed = limited(raw).trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
