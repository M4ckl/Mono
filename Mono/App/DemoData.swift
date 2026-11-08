#if DEBUG
import Foundation
import SwiftData

/// Sample blocks and ~6 weeks of expenses for screen recordings (`-uiTesting -demoData`).
/// Debug builds only, and only into the in-memory UI-testing store.
enum DemoData {
    static var isRequested: Bool {
        LaunchArguments.isUITesting && ProcessInfo.processInfo.arguments.contains("-demoData")
    }

    static func seed(into context: ModelContext, now: Date = .now, calendar: Calendar = .current) {
        // name, currency, typical spend, chance of a purchase per day, expense names
        let plan: [(String, Currency, Double, Double, [String])] = [
            ("Groceries", .usd, 38, 0.75, ["Market", "Bakery", "Fruit", "Weekly shop"]),
            ("Coffee", .usd, 5.5, 0.9, ["Latte", "Flat white", "Espresso"]),
            ("Transport", .usd, 14, 0.55, ["Metro", "Taxi", "Fuel"]),
            ("Dining Out", .eur, 28, 0.6, ["Dinner", "Lunch", "Brunch"]),
        ]
        var rng = SeededGenerator(seed: 7)
        let start = calendar.date(byAdding: .day, value: -44, to: calendar.startOfDay(for: now)) ?? now
        for (index, item) in plan.enumerated() {
            let block = SpendingBlock(name: item.0, currency: item.1, order: index,
                                      createdAt: start.addingTimeInterval(Double(index)))
            context.insert(block)
            for dayOffset in 0...44 {
                guard let day = calendar.date(byAdding: .day, value: dayOffset, to: start),
                      Double.random(in: 0...1, using: &rng) < item.3 else { continue }
                let hour = Double(Int.random(in: 8...20, using: &rng))
                let date = day.addingTimeInterval(hour * 3600)
                guard date <= now else { continue }
                // An occasional big purchase gives the chart and the needs/wants split some shape.
                let spike = Double.random(in: 0...1, using: &rng) < 0.12 ? Double.random(in: 2...3.5, using: &rng) : 1
                let raw = item.2 * Double.random(in: 0.55...1.4, using: &rng) * spike
                let amount = Decimal(string: String(format: "%.2f", raw)) ?? 0
                let name = item.4[Int.random(in: 0..<item.4.count, using: &rng)]
                context.insert(ExpenseTransaction(amount: amount, name: name, date: date,
                                                  timeZone: calendar.timeZone, block: block))
            }
        }
        try? context.save()
    }
}

/// SplitMix64, so the sample data is the same on every launch.
private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
#endif
