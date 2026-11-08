import XCTest

/// Walks every screen slowly on sample data for the website video. Skipped unless the runner gets
/// `TEST_RUNNER_DEMO_MARKERS=<file>`; each scene's start time is appended to that file.
final class DemoRecordingUITests: XCTestCase {

    private var app: XCUIApplication!
    private var markers: String?

    @MainActor
    override func setUp() async throws {
        markers = ProcessInfo.processInfo.environment["DEMO_MARKERS"]
        try XCTSkipIf(markers == nil, "Only for recording the demo video")
        continueAfterFailure = true
        app = XCUIApplication()
    }

    @MainActor
    func testDemoWalkthrough() {
        launch(onboarding: true)
        mark("onboarding")
        pause(7)
        app.buttons["GET STARTED"].tapIfExists()
        pause(2)

        // Add an expense: name, amount, block, slide.
        mark("addExpense")
        let name = app.textFields["expenseNameField"]
        if name.waitForExistence(timeout: 5) {
            name.tap()
            type("Flat white", into: name)
        }
        let amount = app.textFields["amountField"]
        if amount.waitForExistence(timeout: 3) {
            amount.tap()
            type("4.80", into: amount)
        }
        pause(0.8)
        app.buttons.containing(NSPredicate(format: "label CONTAINS[c] 'GROCERIES'")).firstMatch.tapIfExists()
        pause(1)
        let coffee = app.buttons.containing(NSPredicate(format: "label CONTAINS[c] 'COFFEE'")).firstMatch
        coffee.tapIfExists()
        pause(1.2)
        let slider = app.buttons["SWIPE TO ADD"]
        if slider.waitForExistence(timeout: 3) {
            slider.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.5))
                .press(forDuration: 0.2,
                       thenDragTo: slider.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5)),
                       withVelocity: .slow, thenHoldForDuration: 0.2)
        }
        pause(2.5)

        // Trends: month overview, then one block's details.
        mark("trends")
        app.buttons["Trends"].tapIfExists()
        pause(3)
        let card = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS[c] 'GROCERIES' AND value == 'Collapsed'")).firstMatch
        card.tapIfExists()
        pause(4)
        app.swipeUp(velocity: .slow)
        pause(2.5)
        app.swipeDown(velocity: .slow)
        pause(1.5)

        // Settings from the Trends gear.
        mark("settings")
        app.buttons["Settings"].tapIfExists()
        pause(2.5)
        app.buttons.containing(NSPredicate(format: "label CONTAINS 'Currencies'")).firstMatch.tapIfExists()
        pause(3)
        tapBack()
        pause(1.2)
        let widgetRow = app.buttons.containing(NSPredicate(format: "label CONTAINS 'Home Screen Widget'")).firstMatch
        if widgetRow.exists, !widgetRow.isHittable { app.swipeUp(velocity: .slow) }
        widgetRow.tapIfExists()
        pause(3)
        tapBack()
        pause(1)
        app.buttons["Close"].tapIfExists()
        pause(1)
        tapBack()
        pause(1.5)

        // Blocks: list, edit a block, full history.
        mark("blocks")
        app.buttons["Blocks"].tapIfExists()
        pause(3)
        app.buttons.containing(NSPredicate(format: "label CONTAINS[c] 'GROCERIES'")).firstMatch.tapIfExists()
        pause(3.5)
        app.buttons["More transactions"].tapIfExists()
        pause(3)
        tapBack()
        pause(1)
        tapBack()
        pause(1.5)
        mark("end")
    }

    @MainActor
    func testDemoBlocks() {
        launch(onboarding: false)
        pause(2)
        mark("blocks")
        app.buttons["Blocks"].tapIfExists()
        pause(3.5)
        app.buttons.containing(NSPredicate(format: "label CONTAINS[c] 'GROCERIES'")).firstMatch.tapIfExists()
        pause(3.5)
        app.buttons["More transactions"].tapIfExists()
        pause(3)
        app.swipeUp(velocity: .slow)
        pause(1.5)
        tapBack()
        pause(1.5)
        tapBack()
        pause(2)
        mark("end")
    }

    /// One continuous take for the website's live story: entry → Blocks → edit → history → Trends → Settings
    /// (Currencies, Widget). Each `mark` is a moment the page's steps are timed against.
    @MainActor
    func testDemoLiveStory() {
        launch(onboarding: false)
        let amount = app.textFields["amountField"]
        _ = amount.waitForExistence(timeout: 5)
        pause(1.5)
        mark("start")
        pause(1.2)
        amount.tap()
        pause(0.5)
        mark("typeStart")
        for character in "4.80" {
            amount.typeText(String(character))
            pause(0.45)
        }
        mark("typeEnd")
        pause(1.0)
        let name = app.textFields["expenseNameField"]
        if name.waitForExistence(timeout: 3) {
            name.tap()
            pause(0.4)
            mark("nameStart")
            for character in "Flat white" {
                name.typeText(String(character))
                pause(0.14)
            }
            mark("nameEnd")
        }
        pause(1.2)
        let slider = app.buttons["SWIPE TO ADD"]
        if slider.waitForExistence(timeout: 3) {
            mark("swipeStart")
            slider.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.5))
                .press(forDuration: 0.25,
                       thenDragTo: slider.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5)),
                       withVelocity: .slow, thenHoldForDuration: 0.15)
        }
        mark("added")
        pause(2.2)

        app.buttons["Blocks"].tapIfExists()
        mark("blocksOpen")
        pause(2.6)
        app.buttons.containing(NSPredicate(format: "label CONTAINS[c] 'GROCERIES'")).firstMatch.tapIfExists()
        mark("editOpen")
        pause(2.6)
        app.buttons["More transactions"].tapIfExists()
        mark("historyOpen")
        pause(2.8)

        tapBack()
        pause(0.7)
        tapBack()
        pause(0.7)
        tapBack()
        pause(0.8)
        app.buttons["Trends"].tapIfExists()
        mark("trendsOpen")
        pause(2.4)
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS[c] 'GROCERIES' AND value == 'Collapsed'")).firstMatch.tapIfExists()
        mark("expand")
        pause(3.2)

        app.buttons["Settings"].tapIfExists()
        mark("settingsOpen")
        pause(2.4)
        app.buttons.containing(NSPredicate(format: "label CONTAINS 'Currencies'")).firstMatch.tapIfExists()
        mark("currenciesOpen")
        pause(2.8)
        tapBack()
        pause(0.8)
        let widgetRow = app.buttons.containing(NSPredicate(format: "label CONTAINS 'Home Screen Widget'")).firstMatch
        if widgetRow.exists, !widgetRow.isHittable { app.swipeUp(velocity: .slow) }
        widgetRow.tapIfExists()
        mark("widgetOpen")
        pause(3.0)
        mark("end")
    }

    // MARK: - Helpers

    @MainActor
    private func launch(onboarding: Bool) {
        // Onboarding: no `-hasSeenOnboarding` argument, since an argument would override the app's own write
        // when GET STARTED is tapped. The recording script clears the stored flag first.
        app.launchArguments = ["-uiTesting", "-demoData"] + (onboarding ? [] : ["-hasSeenOnboarding", "YES"]) + [
                               "-appLanguage", "en", "-mainCurrencies", "USD,EUR,GBP",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
    }

    private func mark(_ scene: String) {
        guard let markers else { return }
        let line = "\(scene) \(Date().timeIntervalSince1970)\n"
        if let handle = FileHandle(forWritingAtPath: markers) {
            handle.seekToEndOfFile()
            handle.write(Data(line.utf8))
            try? handle.close()
        } else {
            FileManager.default.createFile(atPath: markers, contents: Data(line.utf8))
        }
    }

    private func pause(_ seconds: TimeInterval) {
        Thread.sleep(forTimeInterval: seconds)
    }

    @MainActor
    private func type(_ text: String, into field: XCUIElement) {
        for character in text {
            field.typeText(String(character))
            pause(0.09)
        }
    }

    @MainActor
    private func tapBack() {
        let back = app.buttons.matching(identifier: "Back").allElementsBoundByIndex.last { $0.isHittable }
        back?.tap()
    }
}

private extension XCUIElement {
    @MainActor
    func tapIfExists() {
        if waitForExistence(timeout: 3) { tap() }
    }
}
