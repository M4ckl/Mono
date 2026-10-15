import XCTest

final class ExpenseEntryUITests: XCTestCase {

    private var app: XCUIApplication!

    @MainActor
    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments += ["-uiTesting", "-hasSeenOnboarding", "YES"]
        app.launch()
        createBlock(named: "Food")
    }

    /// The pills close the keyboard as their menu opens (ExpenseEntryCard `dismissKeyboard`).
    @MainActor
    func testOpeningThePillMenusClosesTheKeyboard() throws {
        for (pill, menuItem) in [("Currency", "EUR"), ("Block", "Food")] {
            let amount = app.textFields["Amount"]
            amount.tap()
            XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 3), "keyboard should open")

            app.buttons[pill].tap()

            XCTAssertTrue(app.buttons[menuItem].waitForExistence(timeout: 3), "\(pill) menu should open")
            XCTAssertTrue(waitForKeyboardToClose(), "keyboard should close when the \(pill) menu opens")
            app.buttons[menuItem].tap()
        }
    }

    @MainActor
    func testTappingACardInEditModeDoesNotOpenTheEditor() throws {
        app.buttons["Blocks"].tap()
        let card = app.buttons.containing(NSPredicate(format: "label CONTAINS[c] 'FOOD'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 3))

        card.press(forDuration: 0.8)
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 3), "long press should enter edit mode")

        card.tap()
        XCTAssertFalse(app.textFields["Name"].waitForExistence(timeout: 1.5), "edit screen must not open in edit mode")
    }

    /// The field shows the cleaned amount: no leading zero, one separator, two decimals.
    @MainActor
    func testAmountFieldShowsTheSanitisedValue() throws {
        let amount = app.textFields["Amount"]
        amount.tap()
        amount.typeText("007.123.4")

        XCTAssertEqual(amount.value as? String, "7.12")
    }

    @MainActor
    private func createBlock(named name: String) {
        let field = app.textFields["Name"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(name)
        app.buttons["CREATE CATEGORY BLOCK"].tap()
        XCTAssertTrue(app.textFields["Amount"].waitForExistence(timeout: 5))
    }

    @MainActor
    private func waitForKeyboardToClose() -> Bool {
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: app.keyboards.firstMatch)
        return XCTWaiter().wait(for: [gone], timeout: 3) == .completed
    }
}
