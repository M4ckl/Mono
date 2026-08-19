import Foundation

enum Currency: String, CaseIterable {
    case usd = "USD"
    case eur = "EUR"
    case pln = "PLN"

    func defaultRate(to target: Currency) -> Double {
        let pair = "\(self.rawValue)-\(target.rawValue)"
        switch pair {
        case "USD-EUR": return 0.92
        case "EUR-USD": return 1.08
        case "USD-PLN": return 4.00
        case "PLN-USD": return 0.25
        case "EUR-PLN": return 4.30
        case "PLN-EUR": return 0.23
        default: return 1.0
        }
    }
}
