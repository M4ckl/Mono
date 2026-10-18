import Foundation

/// The block's most used expense names, shown as pills above the keyboard while the name field is focused.
/// `ranked(_:)` does the expensive grouping once per block; `matching(_:in:)` filters it per keystroke.
nonisolated enum ExpenseNameSuggestions {
    static let limit = 8

    struct Use: Sendable {
        let name: String?
        let date: Date
    }

    struct Ranked: Sendable, Equatable {
        /// Spelled as it was last typed.
        let name: String
        let key: String
    }

    /// Names grouped case-insensitively, most used first; ties go to the most recently used, then A–Z.
    static func ranked(_ uses: [Use]) -> [Ranked] {
        var groups: [String: (name: String, count: Int, latest: Date)] = [:]
        for use in uses {
            guard let name = use.name.flatMap(ExpenseName.normalized) else { continue }
            let key = name.lowercased()
            if var group = groups[key] {
                group.count += 1
                if use.date > group.latest {
                    group.latest = use.date
                    group.name = name
                }
                groups[key] = group
            } else {
                groups[key] = (name, 1, use.date)
            }
        }
        return groups
            .sorted { lhs, rhs in
                if lhs.value.count != rhs.value.count { return lhs.value.count > rhs.value.count }
                if lhs.value.latest != rhs.value.latest { return lhs.value.latest > rhs.value.latest }
                return lhs.key < rhs.key
            }
            .map { Ranked(name: $0.value.name, key: $0.key) }
    }

    /// With `typed` text, only names starting with it are kept, and the name already typed is left out.
    static func matching(_ typed: String, in ranked: [Ranked], limit: Int = limit) -> [String] {
        let query = typed.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return ranked
            .lazy
            .filter { query.isEmpty || ($0.key.hasPrefix(query) && $0.key != query) }
            .prefix(limit)
            .map(\.name)
    }
}
