import Foundation

nonisolated struct TrendAnalysis: Sendable, Hashable {
    let needs: Double
    let wants: Double
    let extra: Double

    static let zero = TrendAnalysis(needs: 0, wants: 0, extra: 0)

    static func calculate(entries: [SpendingEntry], daysInPeriod: Int) -> TrendAnalysis {
        guard !entries.isEmpty, daysInPeriod > 0 else { return .zero }

        let median = median(of: entries.map(\.amount).sorted())

        let needsLimit = max(median * 1.2, 30.0)
        let wantsLimit = max(median * 3.0, 100.0)

        var needs: Double = 0
        var wants: Double = 0
        var extra: Double = 0

        for amount in entries.map(\.amount) {
            if amount <= needsLimit {
                needs += amount
            } else if amount <= wantsLimit {
                needs += needsLimit
                wants += amount - needsLimit
            } else {
                needs += needsLimit
                wants += wantsLimit - needsLimit
                extra += amount - wantsLimit
            }
        }

        return TrendAnalysis(needs: needs, wants: wants, extra: extra)
    }

    private static func median(of sorted: [Double]) -> Double {
        let count = sorted.count
        guard count > 0 else { return 0 }
        return count.isMultiple(of: 2)
            ? (sorted[count / 2 - 1] + sorted[count / 2]) / 2
            : sorted[count / 2]
    }
}
