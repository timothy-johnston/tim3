import XCTest

final class HelpTests: Tim3TestCase {
    private var helpWindow: XCUIElement {
        app.windows["tim3 Help"]
    }

    func testTheHelpMenuOpensHelpAndClosingTheMainWindowStillQuits() {
        launch()

        chooseMenuItem(["Help", "tim3 Help"])
        XCTAssertTrue(helpWindow.waitForExistence(timeout: 5))
        XCTAssertTrue(helpWindow.staticTexts["Keyboard Shortcuts"].exists)
        XCTAssertTrue(helpWindow.staticTexts["Session Files"].exists)
        checkpoint("28-help")

        row(Self.loginBug).click()
        app.typeKey("w", modifierFlags: [.command, .shift])

        XCTAssertTrue(app.wait(for: .notRunning, timeout: 10))
    }

    func testAboutShowsTheVersion() {
        launch()

        chooseMenuItem(["tim3", "About tim3"])

        let version = app.staticTexts.matching(NSPredicate(format: "value CONTAINS 'Version 0.1.0'")).firstMatch
        XCTAssertTrue(version.waitForExistence(timeout: 5))
    }
}
