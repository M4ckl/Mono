import Foundation

/// The one rule for expense names: cleaned (`UserText`), trimmed, at most `maxLength` characters, empty means no name.
nonisolated enum ExpenseName {
    static let maxLength = 28

    static func limited(_ raw: String) -> String {
        UserText.limited(raw, to: maxLength)
    }

    static func normalized(_ raw: String) -> String? {
        let trimmed = limited(raw).trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
