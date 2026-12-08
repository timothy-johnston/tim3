import XCTest

final class RenameTests: Tim3TestCase {
    func testRenameFromTheContextMenuPersistsAcrossRelaunchAndResets() {
        launch()

        row(Self.darkMode).rightClick()
        app.menuItems["Rename…"].click()
        let field = app.textFields["rename-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertTrue(waitForKeyboardFocus(field))
        field.typeKey("a", modifierFlags: .command)
        field.typeText("Dark mode work\n")

        XCTAssertTrue(waitUntil { self.row(Self.darkMode).label == "Dark mode work" })
        XCTAssertTrue(waitUntil {
            (self.settingsJSON["sessionNames"] as? [String: String])?[Self.darkMode] == "Dark mode work"
        })
        checkpoint("07-renamed")

        app.terminate()
        app = makeApp()
        launch()
        XCTAssertEqual(row(Self.darkMode).label, "Dark mode work")

        row(Self.darkMode).rightClick()
        app.menuItems["Reset Name"].click()
        XCTAssertTrue(waitUntil { self.row(Self.darkMode).label == "Add a dark mode toggle to the settings page" })
    }

    func testEscapeCancelsARename() {
        launch()

        row(Self.loginBug).rightClick()
        app.menuItems["Rename…"].click()
        let field = app.textFields["rename-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertTrue(waitForKeyboardFocus(field))
        field.typeText("Something else")
        field.typeKey(.escape, modifierFlags: [])

        XCTAssertTrue(waitUntil { !field.exists })
        XCTAssertEqual(row(Self.loginBug).label, "Fix login redirect loop")
    }
}
