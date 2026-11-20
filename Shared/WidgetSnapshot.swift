import Foundation

/// What the widgets show. The app computes it (`WidgetSnapshotBuilder`) and stores it as JSON in the App Group;
/// the widget never opens the SwiftData store. Compiled into both the app and the widget extension.
nonisolated struct WidgetSnapshot: Codable, Sendable, Equatable {
    /// One month of spending: the total of all blocks or of one block.
    struct Panel: Codable, Sendable, Equatable {
        /// The block's name; `nil` for the total of all blocks.
        var blockName: String?
        var currency: String
        var total: Decimal
        var needs: Decimal
        var extra: Decimal
        var wants: Decimal
        /// One total per day of the month, day 1 first.
        var dailyTotals: [Decimal]
    }

    /// The month the panels cover; `current(at:calendar:)` zeroes them once it's another month.
    var year: Int
    var month: Int
    /// 0 shows "NO BLOCKS YET".
    var blockCount: Int
    /// The app's language (`AppLanguage` code), applied as the widget's locale; `nil` follows the device.
    var languageCode: String?
    /// "light" / "dark" for a fixed widget look; `nil` follows the system. Optional, so older snapshots still decode.
    var appearance: String? = nil
    var small: Panel?
    var medium: Panel?
    /// 2–3 blocks (fewer when fewer exist).
    var large: [Panel]

    static let kind = "MonoWidget"

    /// Opened by tapping the widget: the app shows the expense entry with the amount focused. The `mono` scheme
    /// is deliberately not registered in Info.plist, so other apps can't trigger it.
    static let addExpenseURL = URL(string: "mono://add-expense")

    static func isAddExpense(_ url: URL) -> Bool {
        url.scheme == "mono" && url.host() == "add-expense"
    }

    /// `self` when it covers `now`'s month; otherwise that month with nothing spent yet.
    func current(at now: Date, calendar: Calendar) -> WidgetSnapshot {
        let calendar = calendar.gregorianMatching
        let components = calendar.dateComponents([.year, .month], from: now)
        guard let year = components.year, let month = components.month,
              year != self.year || month != self.month else { return self }
        let days = calendar.range(of: .day, in: .month, for: now)?.count ?? 0
        let reset = { (panel: Panel) in
            Panel(blockName: panel.blockName, currency: panel.currency, total: 0, needs: 0, extra: 0, wants: 0,
                  dailyTotals: Array(repeating: 0, count: days))
        }
        return WidgetSnapshot(year: year, month: month, blockCount: blockCount, languageCode: languageCode,
                              appearance: appearance,
                              small: small.map(reset), medium: medium.map(reset), large: large.map(reset))
    }
}
