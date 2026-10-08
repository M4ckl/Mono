import Foundation

nonisolated extension Double {
    func roundedToCents() -> Double {
        (self * 100).rounded() / 100
    }
}
