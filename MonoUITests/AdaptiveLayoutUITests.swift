import XCTest

/// Adaptive main screen (spec §8.4): portrait phones get the expense entry; landscape and the iPhone Duo
/// inner display get Blocks and Trends side by side, with Settings opening in the Blocks pane.
final class AdaptiveLayoutUITests: XCTestCase {

    private var app: XCUIApplication!

    @MainActor
    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments += ["-uiTesting", "-hasSeenOnboarding", "YES", "-appLanguage", "en",
                                "-mainCurrencies", "PLN,USD,EUR", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        XCUIDevice.shared.orientation = .portrait
        app.launch()
        createBlock(named: "Food")
    }

    @MainActor
    override func tearDown() async throws {
        XCUIDevice.shared.orientation = .portrait
    }

    @MainActor
    func testLandscapeShowsBlocksAndTrendsInsteadOfTheEntry() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        try skipUnlessWide()

        XCTAssertTrue(app.navigationBars["BLOCKS"].waitForExistence(timeout: 3), "Blocks is the leading pane")
        XCTAssertTrue(app.staticTexts["trendsPaneHeader"].exists, "Trends is the trailing pane")
        XCTAssertFalse(app.textFields["amountField"].exists, "no expense entry in two-pane")

        app.buttons["Settings"].tap()
        let settingsTitle = app.staticTexts["SETTINGS"]
        XCTAssertTrue(settingsTitle.waitForExistence(timeout: 3))
        XCTAssertLessThan(settingsTitle.frame.midX, app.windows.firstMatch.frame.midX, "Settings opens in the leading pane")
        XCTAssertTrue(app.staticTexts["trendsPaneHeader"].exists, "Trends stays visible next to Settings")
        app.buttons["Close"].tap()
        XCTAssertTrue(app.navigationBars["BLOCKS"].waitForExistence(timeout: 3))

        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(app.textFields["amountField"].waitForExistence(timeout: 3), "portrait goes back to the entry")
    }

    /// The create form opens inside the Blocks pane and keeps the keyboard (spec §8.4.2).
    @MainActor
    func testAddBlockInLandscapeOpensInTheBlocksPane() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        try skipUnlessWide()

        app.buttons["ADD BLOCK"].tap()
        let field = app.textFields["blockNameField"]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        XCTAssertLessThan(field.frame.maxX, app.windows.firstMatch.frame.midX + 1, "the form stays in the leading pane")
        let focused = expectation(for: NSPredicate(format: "hasKeyboardFocus == true"), evaluatedWith: field)
        XCTAssertEqual(XCTWaiter().wait(for: [focused], timeout: 3), .completed, "the name field keeps the keyboard")

        field.typeText("Travel")
        app.buttons["createBlockButton"].tap()
        XCTAssertTrue(app.buttons.containing(NSPredicate(format: "label CONTAINS[c] 'TRAVEL'")).firstMatch
            .waitForExistence(timeout: 3), "the new block appears in the pane")
    }

    @MainActor
    func testKeyboardLeavesTheSlideButtonVisible() throws {
        let amount = app.textFields["amountField"]
        amount.tap()
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 3))
        // Let keyboard avoidance settle.
        let slider = app.buttons["SWIPE TO ADD"]
        // A missing slider has a zero frame, which would pass the check below.
        XCTAssertTrue(slider.exists)
        XCTAssertGreaterThan(slider.frame.height, 0)
        let settled = expectation(for: NSPredicate { _, _ in slider.frame.maxY <= keyboard.frame.minY + 1 }, evaluatedWith: slider)
        XCTAssertEqual(XCTWaiter().wait(for: [settled], timeout: 3), .completed,
                       "slider \(slider.frame) is under the keyboard \(keyboard.frame)")
    }

    @MainActor
    private func skipUnlessWide() throws {
        let window = app.windows.firstMatch
        let wide = expectation(for: NSPredicate { _, _ in window.frame.width > window.frame.height }, evaluatedWith: window)
        try XCTSkipUnless(XCTWaiter().wait(for: [wide], timeout: 3) == .completed, "this display doesn't rotate")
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
}
