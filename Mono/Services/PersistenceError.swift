import Foundation
import SwiftData

/// Rejections from the repositories. The descriptions are shown to the user as-is.
nonisolated enum PersistenceError: LocalizedError, Equatable {
    case amountTooSmall(Currency)
    case rateOutOfRange
    case conversionZeroesAmounts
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
}

extension Error {
    /// User-facing text: our own `PersistenceError` message, or a generic one for store failures.
    var userMessage: String {
        (self as? PersistenceError)?.errorDescription ?? String(localized: "Mono couldn't save this change. Please try again.")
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
