import Foundation

/// The in-app language choice. `system` follows the device; the rest are in display order.
nonisolated enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case system
    case english = "en"
    case polish = "pl"
    case german = "de"
    case hindi = "hi"
    case spanish = "es"
    case russian = "ru"
    case ukrainian = "uk"
    case chinese = "zh-Hans"

    var id: String { rawValue }

    /// The language's own name (never translated). `nil` for `system`, which is a localized key.
    var nativeName: String? {
        switch self {
        case .system: nil
        case .english: "English"
        case .polish: "Polski"
        case .german: "Deutsch"
        case .hindi: "हिन्दी"
        case .spanish: "Español"
        case .russian: "Русский"
        case .ukrainian: "Українська"
        case .chinese: "简体中文"
        }
    }

    /// `nil` means the device language.
    var locale: Locale? {
        self == .system ? nil : Locale(identifier: rawValue)
    }
}
