import Foundation
import SwiftData

/// Rejections from the repositories. The descriptions are shown to the user as-is.
nonisolated enum PersistenceError: LocalizedError, Equatable {
    case amountTooSmall(Currency)
    case rateOutOfRange
    case conversionZeroesAmounts
    case conversionTooLarge
    case unknownCurrency(String)
    case emptyName

    var errorDescription: String? {
        switch self {
        case .amountTooSmall(let currency):
            String(localized: "This amount is less than 0.01 \(currency.rawValue) after conversion.")
        case .rateOutOfRange:
            String(localized: "The rate must be between \(ExchangeRate.allowed.lowerBound.formatted()) and \(ExchangeRate.allowed.upperBound.formatted()).")
        case .conversionZeroesAmounts:
            String(localized: "This rate would turn some past amounts into 0.00. Use a larger rate.")
        case .conversionTooLarge:
            String(localized: "This rate would make some past amounts too large. Use a smaller rate.")
        case .unknownCurrency(let code):
            String(localized: "This block's currency (\(code)) isn't supported. Pick a currency on the block's edit screen first.")
        case .emptyName:
            String(localized: "A block needs a name.")
        }
    }
}

nonisolated enum ExchangeRate {
    /// Accepted range for a user-entered conversion rate.
    static let allowed: ClosedRange<Decimal> = Decimal(sign: .plus, exponent: -3, significand: 1)...1000
    /// A converted amount above this (10¹⁵) is refused: repeated ×1000 conversions would otherwise overflow `Decimal`.
    static let maxConvertedAmount = Decimal(sign: .plus, exponent: 15, significand: 1)
}

extension Error {
    /// Domain and code only (never the description, which can carry user data), so logs can be read publicly.
    var logDescription: String {
        let error = self as NSError
        return "\(error.domain) \(error.code)"
    }

    /// User-facing text: our own `PersistenceError` / `BackupError` message, or a generic one for store failures.
    var userMessage: String {
        (self as? PersistenceError)?.errorDescription
            ?? (self as? BackupError)?.errorDescription
            ?? String(localized: "Mono couldn't save this change. Please try again.")
    }
}

extension ModelContext {
    /// Saves now instead of waiting for autosave; on failure drops the pending changes so the UI
    /// doesn't show data that never reached the store.
    func saveOrRollback() throws {
        do {
            try save()
        } catch {
            rollback()
            throw error
        }
    }
}
