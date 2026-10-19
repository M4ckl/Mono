import XCTest

final class MonoUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testFirstLaunchShowsTheCreateBlockForm() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting", "-hasSeenOnboarding", "YES", "-appLanguage", "en"]
        app.launch()

        XCTAssertTrue(app.textFields["blockNameField"].waitForExistence(timeout: 5), "an empty store shows the create-block form")
    }
}
