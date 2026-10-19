import Foundation

/// How the main screen is laid out (spec §8.4.1). Pure: the view passes plain flags.
nonisolated enum LayoutMode: Equatable, Sendable {
    /// No blocks yet: only the create form.
    case createOnly
    /// The expense entry, with Trends as an overlay and Blocks as a push (every iPhone, and the iPhone Duo
    /// inner display held tall).
    case single
    /// iPhone Duo inner display held wide: Blocks and Trends side by side, no expense entry. Blocks has its
    /// own create path, so this doesn't need blocks.
    case twoPane

    static func resolve(isRegularWidth: Bool, isWiderThanTall: Bool, hasBlocks: Bool) -> LayoutMode {
        if isRegularWidth && isWiderThanTall { return .twoPane }
        return hasBlocks ? .single : .createOnly
    }
}
