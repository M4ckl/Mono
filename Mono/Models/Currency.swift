import Foundation

nonisolated enum Currency: String, CaseIterable, Sendable {
    case usd = "USD"
    case eur = "EUR"
    case pln = "PLN"
}
