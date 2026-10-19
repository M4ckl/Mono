import XCTest

final class ExpenseEntryUITests: XCTestCase {

    private var app: XCUIApplication!

    @MainActor
    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        // English and fixed main currencies, so "Food" and "EUR" match whatever the simulator has saved.
        app.launchArguments += ["-uiTesting", "-hasSeenOnboarding", "YES", "-appLanguage", "en",
                                "-mainCurrencies", "PLN,USD,EUR", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        createBlock(named: "Food")
    }

    /// The pills close the keyboard as their menu opens (ExpenseEntryCard `dismissKeyboard`).
    @MainActor
    func testOpeningThePillMenusClosesTheKeyboard() throws {
        for (pill, menuItem) in [("Currency", "EUR"), ("Block", "Food")] {
            let amount = app.textFields["amountField"]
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

    /// The core flow: an amount, a drag of the knob to the end, then "ADDED" and a cleared field.
    @MainActor
    func testSlideToConfirmAddsTheExpense() throws {
        let amount = app.textFields["amountField"]
        amount.tap()
        amount.typeText("12")

        let slider = app.buttons["SWIPE TO ADD"]
        XCTAssertTrue(slider.waitForExistence(timeout: 3))
        let knob = slider.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.5))
        knob.press(forDuration: 0.1, thenDragTo: slider.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5)))

        XCTAssertTrue(app.buttons["ADDED"].waitForExistence(timeout: 3), "the slider confirms the expense")
        XCTAssertNotEqual(amount.value as? String, "12", "the amount is cleared for the next expense")
    }

    @MainActor
    func testAmountFieldShowsTheSanitisedValue() throws {
        let amount = app.textFields["amountField"]
        amount.tap()
        // One key at a time, at a human pace: the field cleans each change before the next key arrives.
        for key in "007.123.4" {
            amount.typeText(String(key))
        }

        XCTAssertEqual(amount.value as? String, "7.12")
    }

    /// Name and amount share one focus value: switching only changes the keyboard type, it never closes.
    @MainActor
    func testSwitchingBetweenNameAndAmountKeepsTheKeyboard() throws {
        let name = app.textFields["expenseNameField"]
        let amount = app.textFields["amountField"]

        name.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 3), "keyboard should open for the name")
        XCTAssertTrue(hasFocus(name))

        amount.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 3), "keyboard should stay for the amount")
        XCTAssertTrue(hasFocus(amount), "the amount should take the focus")

        name.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 3), "keyboard should stay for the name")
        XCTAssertTrue(hasFocus(name), "the name should take the focus back")
    }

    @MainActor
    private func hasFocus(_ field: XCUIElement) -> Bool {
        let focused = expectation(for: NSPredicate(format: "hasKeyboardFocus == true"), evaluatedWith: field)
        return XCTWaiter().wait(for: [focused], timeout: 3) == .completed
    }

    @MainActor
    private func createBlock(named name: String) {
        let field = app.textFields["blockNameField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(name)
        app.buttons["createBlockButton"].tap()
        XCTAssertTrue(app.textFields["amountField"].waitForExistence(timeout: 5))
    }

    @MainActor
    private func waitForKeyboardToClose() -> Bool {
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: app.keyboards.firstMatch)
        return XCTWaiter().wait(for: [gone], timeout: 3) == .completed
    }
}
