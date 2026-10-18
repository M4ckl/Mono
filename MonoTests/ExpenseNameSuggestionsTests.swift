import Testing
import Foundation
@testable import Mono

extension ExpenseNameSuggestions {
    /// `ranked` + `matching` in one call, for the tests.
    static func mostCommon(in uses: [Use], matching typed: String = "", limit: Int = limit) -> [String] {
        matching(typed, in: ranked(uses), limit: limit)
    }
}

struct ExpenseNameSuggestionsTests {

    private func use(_ name: String?, day: Int) -> ExpenseNameSuggestions.Use {
        .init(name: name, date: date(2026, 1, day))
    }

    @Test func ranksByCountThenRecency() {
        let uses = [use("Coffee", day: 1), use("Bus", day: 2), use("coffee", day: 3), use("Lunch", day: 4)]
        #expect(ExpenseNameSuggestions.mostCommon(in: uses) == ["coffee", "Lunch", "Bus"])
    }

    @Test func skipsBlankNames() {
        let uses = [use(nil, day: 1), use("   ", day: 2), use("Taxi", day: 3)]
        #expect(ExpenseNameSuggestions.mostCommon(in: uses) == ["Taxi"])
    }

    @Test func filtersByTypedPrefix() {
        let uses = [use("Coffee", day: 1), use("Cola", day: 2), use("Bus", day: 3)]
        #expect(ExpenseNameSuggestions.mostCommon(in: uses, matching: "co") == ["Cola", "Coffee"])
    }

    @Test func leavesOutTheNameAlreadyTyped() {
        let uses = [use("Coffee", day: 1), use("Co", day: 2)]
        #expect(ExpenseNameSuggestions.mostCommon(in: uses, matching: "Co") == ["Coffee"])
        #expect(ExpenseNameSuggestions.mostCommon(in: uses, matching: "coffee").isEmpty)
    }

    @Test func trimsTheTypedText() {
        let uses = [use("Coffee", day: 1), use("Bus", day: 2)]
        #expect(ExpenseNameSuggestions.mostCommon(in: uses, matching: "  co ") == ["Coffee"])
        #expect(ExpenseNameSuggestions.mostCommon(in: uses, matching: "   ") == ["Bus", "Coffee"])
    }

    @Test func respectsLimitKeepingTheTopNames() {
        let uses = (1...20).map { use("Name \($0)", day: $0) }
        #expect(ExpenseNameSuggestions.mostCommon(in: uses, limit: 3) == ["Name 20", "Name 19", "Name 18"])
    }

    @Test func breaksFullTiesAlphabetically() {
        let uses = [use("Taxi", day: 1), use("Bus", day: 1), use("Metro", day: 1)]
        #expect(ExpenseNameSuggestions.mostCommon(in: uses) == ["Bus", "Metro", "Taxi"])
    }

    @Test func keepsTheNewestSpellingWhateverTheInputOrder() {
        let uses = [use("coffee", day: 5), use("COFFEE", day: 1)]
        #expect(ExpenseNameSuggestions.mostCommon(in: uses) == ["coffee"])
    }

    @Test func groupsNonLatinNamesCaseInsensitively() {
        let uses = [use("Ćwiczenia", day: 1), use("ćwiczenia", day: 2), use("Їжа", day: 3)]
        #expect(ExpenseNameSuggestions.mostCommon(in: uses) == ["ćwiczenia", "Їжа"])
        #expect(ExpenseNameSuggestions.mostCommon(in: uses, matching: "їж") == ["Їжа"])
    }
}
