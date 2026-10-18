import Testing
@testable import Mono

struct UserTextTests {

    @Test func dropsBidiOverridesAndZeroWidthSpaces() {
        #expect(UserText.cleaned("Food\u{202E}tsil\u{200B}") == "Foodtsil")
    }

    @Test func keepsTheZeroWidthNonJoiner() {
        let persian = "می\u{200C}خواهم"
        #expect(UserText.cleaned(persian) == persian)
    }

    @Test func turnsLineBreaksIntoSpaces() {
        #expect(UserText.cleaned("Rent\nMarch\r\u{2028}") == "Rent March  ")
    }

    @Test func keepsEmojiSequencesAndFlags() {
        let family = "👨‍👩‍👧"
        let scotland = "🏴󠁧󠁢󠁳󠁣󠁴󠁿"
        #expect(UserText.cleaned(family + scotland) == family + scotland)
    }

    @Test func capsCharactersAndStackedMarks() {
        #expect(UserText.limited(String(repeating: "a", count: 50), to: 10).count == 10)
        let zalgo = "e" + String(repeating: "\u{0301}", count: 500)
        #expect(UserText.limited(zalgo + "x", to: 3).unicodeScalars.count <= 24)
    }

    @Test func blockNamesAreCappedAndCleaned() {
        #expect(BlockName.normalized(String(repeating: "b", count: 60))?.count == BlockName.maxLength)
        #expect(BlockName.normalized(" \u{202E}Gym\n") == "Gym")
        #expect(BlockName.normalized("\u{200B}\u{202E}") == nil)
    }

    @Test func expenseNamesAreCleaned() {
        #expect(ExpenseName.normalized("Taxi\u{202E}") == "Taxi")
    }
}
