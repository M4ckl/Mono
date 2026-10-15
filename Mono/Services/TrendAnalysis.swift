import Foundation

/// Median-based needs / wants / extra split of one period's expenses (spec §6.1).
nonisolated struct TrendAnalysis: Sendable, Hashable {
    let needs: Decimal
    let wants: Decimal
    let extra: Decimal

    static let zero = TrendAnalysis(needs: 0, wants: 0, extra: 0)

    /// Lower bounds for the needs / wants limits, so a month of small expenses isn't all "wants".
    struct Floors: Sendable, Hashable {
        let needs: Decimal
        let wants: Decimal

        /// The base values, defined in PLN.
        static let pln = Floors(needs: 30, wants: 100)

        /// `pln` converted to `currency`, so the floors mean the same money in every currency.
        /// An unknown currency keeps the PLN values.
        static func `for`(_ currency: Currency?, converter: any CurrencyConverter) -> Floors {
            guard let currency else { return .pln }
            let rate = converter.rate(from: .pln, to: currency)
            return Floors(needs: (pln.needs * rate).roundedToCents(), wants: (pln.wants * rate).roundedToCents())
        }
    }

    static func calculate(entries: [SpendingEntry], floors: Floors = .pln) -> TrendAnalysis {
        guard !entries.isEmpty else { return .zero }

        let median = median(of: entries.map(\.amount).sorted())

        let needsLimit = max(median * 12 / 10, floors.needs)
        let wantsLimit = max(median * 3, floors.wants)

        var needs: Decimal = 0
        var wants: Decimal = 0
        var extra: Decimal = 0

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

    private static func median(of sorted: [Decimal]) -> Decimal {
        let count = sorted.count
        guard count > 0 else { return 0 }
        return count.isMultiple(of: 2)
            ? (sorted[count / 2 - 1] + sorted[count / 2]) / 2
            : sorted[count / 2]
    }
}
