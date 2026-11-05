import XCTest

/// One realistic walk through the app on a fresh in-memory store: empty state → first block → first expense
/// → Blocks → Trends → Settings (Currencies, Widget) → back.
final class UserJourneyUITests: XCTestCase {

    private var app: XCUIApplication!

    @MainActor
    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments += ["-uiTesting", "-hasSeenOnboarding", "YES", "-appLanguage", "en",
                                "-mainCurrencies", "PLN,USD,EUR", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
    }

    @MainActor
    func testFirstBlockFirstExpenseThenBrowseTheApp() throws {
        // Empty state: only the create form, no expense card.
        let nameField = app.textFields["blockNameField"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        XCTAssertFalse(app.textFields["amountField"].exists)
        nameField.tap()
        nameField.typeText("Groceries")
        app.buttons["createBlockButton"].tap()

        // The expense card replaces the form.
        let amount = app.textFields["amountField"]
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        XCTAssertFalse(app.textFields["blockNameField"].exists)

        // Add an expense with the slider.
        amount.tap()
        amount.typeText("42")
        let slider = app.buttons["SWIPE TO ADD"]
        XCTAssertTrue(slider.waitForExistence(timeout: 3))
        slider.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: slider.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5)))
        XCTAssertTrue(app.buttons["ADDED"].waitForExistence(timeout: 3))

        // Blocks lists the new block.
        app.buttons["Blocks"].tap()
        let card = app.buttons.containing(NSPredicate(format: "label CONTAINS[c] 'GROCERIES'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5), "the block appears on the Blocks screen")
        XCTAssertTrue(app.buttons.containing(NSPredicate(format: "label CONTAINS '42'")).firstMatch.exists,
                      "the block shows the spent amount")
        tapBack()
        XCTAssertTrue(app.textFields["amountField"].waitForExistence(timeout: 5))

        // Trends slides in; Settings opens from there.
        app.buttons["Trends"].tap()
        XCTAssertTrue(app.staticTexts["TRENDS"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["GROCERIES"].exists || app.staticTexts["Groceries"].exists
                      || card.exists || app.buttons.containing(NSPredicate(format: "label CONTAINS[c] 'GROCERIES'")).firstMatch.exists)
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.staticTexts["SETTINGS"].waitForExistence(timeout: 5))

        // Currencies page.
        app.buttons.containing(NSPredicate(format: "label CONTAINS 'Currencies'")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts["CURRENCIES"].waitForExistence(timeout: 5))
        tapBack()
        XCTAssertTrue(app.staticTexts["SETTINGS"].waitForExistence(timeout: 5))

        // Widget page.
        let widgetRow = app.buttons.containing(NSPredicate(format: "label CONTAINS 'Home Screen Widget'")).firstMatch
        if !widgetRow.isHittable { app.swipeUp() }
        widgetRow.tap()
        XCTAssertTrue(app.staticTexts["WIDGET"].waitForExistence(timeout: 5))
        tapBack()
        XCTAssertTrue(app.staticTexts["SETTINGS"].waitForExistence(timeout: 5))

        // Close Settings and Trends: back on the entry screen.
        app.buttons["Close"].tap()
        XCTAssertTrue(app.staticTexts["TRENDS"].waitForExistence(timeout: 5))
        tapBack()
        XCTAssertTrue(app.textFields["amountField"].waitForExistence(timeout: 5))
    }

    /// A pushed page's Back sits above the Trends Back button, so more than one "Back" can exist.
    @MainActor
    private func tapBack() {
        XCTAssertTrue(app.buttons["Back"].firstMatch.waitForExistence(timeout: 5))
        let back = app.buttons.matching(identifier: "Back").allElementsBoundByIndex.last { $0.isHittable }
        XCTAssertNotNil(back, "a hittable Back button")
        back?.tap()
    }
}
