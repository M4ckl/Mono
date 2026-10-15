import Foundation

/// The one rule for block names (spec §5.1): trimmed, never empty.
nonisolated enum BlockName {
    /// The trimmed name, or `nil` when nothing is left.
    static func normalized(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
