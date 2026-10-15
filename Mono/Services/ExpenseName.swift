import Foundation

/// The one rule for expense names: trimmed, at most `maxLength` characters, empty means no name.
nonisolated enum ExpenseName {
    static let maxLength = 28

    /// Cuts typed text to `maxLength`, for the field's `didSet`.
    static func limited(_ raw: String) -> String {
        String(raw.prefix(maxLength))
    }

    /// The name to store, or `nil` when nothing is left after trimming.
    static func normalized(_ raw: String) -> String? {
        let trimmed = limited(raw).trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
