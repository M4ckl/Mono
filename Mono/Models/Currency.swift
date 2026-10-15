import Foundation

/// The currency library. Stored as the raw ISO code, so adding a case needs no schema migration.
nonisolated enum Currency: String, CaseIterable, Sendable {
    case usd = "USD"
    case eur = "EUR"
    case pln = "PLN"
    case gbp = "GBP"
    case uah = "UAH"
    case jpy = "JPY"
    case chf = "CHF"
    case aud = "AUD"
    case rub = "RUB"
    case byn = "BYN"
    case inr = "INR"
    case cny = "CNY"

    /// Full name for the currency library in Settings.
    var name: LocalizedStringResource {
        switch self {
        case .usd: "US Dollar"
        case .eur: "Euro"
        case .pln: "Polish Zloty"
        case .gbp: "British Pound"
        case .uah: "Ukrainian Hryvnia"
        case .jpy: "Japanese Yen"
        case .chf: "Swiss Franc"
        case .aud: "Australian Dollar"
        case .rub: "Russian Ruble"
        case .byn: "Belarusian Ruble"
        case .inr: "Indian Rupee"
        case .cny: "Chinese Yuan"
        }
    }
}
