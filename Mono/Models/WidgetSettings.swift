import Foundation

/// What each widget size shows (Settings → Widget). Small and medium show the month total of all blocks
/// or one block; large shows 2–3 chosen blocks, each laid out like the medium widget.
nonisolated struct WidgetSettings: Sendable, Equatable {
    enum Source: Sendable, Hashable {
        case total
        case block(UUID)
    }

    enum Size: Sendable, CaseIterable {
        case small, medium
    }

    /// The widget's look: following the system, or always light / dark.
    enum Theme: String, Sendable, CaseIterable {
        case system, light, dark
    }

    static let largeBlockCount = 2...3

    var small: Source = .total
    var medium: Source = .total
    /// In the order chosen; read through `largeBlocks(among:)`.
    var largeBlockIDs: [UUID] = []
    /// The currency of the total; `nil` follows the first main currency.
    var currency: Currency? = nil
    var theme: Theme = .system

    func source(for size: Size) -> Source {
        switch size {
        case .small: small
        case .medium: medium
        }
    }

    mutating func setSource(_ source: Source, for size: Size) {
        switch size {
        case .small: small = source
        case .medium: medium = source
        }
    }

    /// `source(for:)` with a deleted block falling back to the total.
    func resolvedSource(for size: Size, among blockIDs: [UUID]) -> Source {
        if case let .block(id) = source(for: size), !blockIDs.contains(id) { return .total }
        return source(for: size)
    }

    /// The chosen blocks that still exist, without repeats (max 3), topped up with the first other blocks to 2.
    func largeBlocks(among blockIDs: [UUID]) -> [UUID] {
        var result: [UUID] = []
        for id in largeBlockIDs where blockIDs.contains(id) && !result.contains(id)
            && result.count < Self.largeBlockCount.upperBound {
            result.append(id)
        }
        for id in blockIDs where result.count < Self.largeBlockCount.lowerBound && !result.contains(id) {
            result.append(id)
        }
        return result
    }
}

extension WidgetSettings.Source {
    nonisolated var storageValue: String {
        switch self {
        case .total: "total"
        case let .block(id): id.uuidString
        }
    }

    nonisolated init(storageValue: String?) {
        self = storageValue.flatMap(UUID.init(uuidString:)).map(Self.block) ?? .total
    }
}
