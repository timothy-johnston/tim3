import XCTest

final class DefaultFolderTests: Tim3TestCase {
    private var folderText: XCUIElement {
        app.staticTexts["default-folder-text"]
    }

    override func prepareEnvironment() throws {
        let settings = #"{"lastFolder":"\#(folder("gamma"))"}"#
        try Data(settings.utf8).write(to: environment.appendingPathComponent("support/tim3.json"))
    }

    func testASetDefaultFolderStartsNewSessionsWithoutAsking() {
        launch()
        XCTAssertTrue(folderText.waitForExistence(timeout: 5))
        XCTAssertEqual(folderText.value as? String, "New sessions ask for a folder.")

        app.links["set-default-folder-button"].click()
        let panel = app.sheets.firstMatch
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        panel.buttons["Set Default"].click()

        XCTAssertTrue(waitUntil { self.settingsJSON["defaultFolder"] as? String == self.folder("gamma") })
        XCTAssertTrue(waitUntil { self.folderText.value as? String == "New sessions start in gamma" })
        XCTAssertTrue(app.links["change-default-folder-button"].exists)
        checkpoint("24-default-folder")

        app.buttons["placeholder-new-session-button"].click()
        XCTAssertTrue(waitUntil { self.claudeLog.count == 1 })
        XCTAssertFalse(app.sheets.firstMatch.exists)
        XCTAssertTrue(claudeLog[0].hasSuffix("cwd=\(folder("gamma")) args="), claudeLog[0])

        app.typeKey("n", modifierFlags: .command)
        XCTAssertTrue(waitUntil { self.claudeLog.count == 2 })
        XCTAssertFalse(app.sheets.firstMatch.exists)

        chooseMenuItem(["File", "Clear Default Folder"])
        XCTAssertTrue(waitUntil { self.settingsJSON["defaultFolder"] == nil })
        app.typeKey("n", modifierFlags: .command)
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        panel.buttons["Cancel"].click()
        XCTAssertEqual(claudeLog.count, 2)
    }

    func testClearInThePlaceholderUnsetsTheDefault() {
        launch()
        app.links["set-default-folder-button"].click()
        let setDefault = app.sheets.firstMatch.buttons["Set Default"]
        XCTAssertTrue(setDefault.waitForExistence(timeout: 5))
        setDefault.click()
        XCTAssertTrue(waitUntil { self.settingsJSON["defaultFolder"] != nil })

        app.links["clear-default-folder-button"].click()

        XCTAssertTrue(waitUntil { self.settingsJSON["defaultFolder"] == nil })
        XCTAssertTrue(waitUntil { self.folderText.value as? String == "New sessions ask for a folder." })
    }
}

final class MissingDefaultFolderTests: Tim3TestCase {
    override func prepareEnvironment() throws {
        let settings = #"{"defaultFolder":"\#(folder("deleted"))","lastFolder":"\#(folder("gamma"))"}"#
        try Data(settings.utf8).write(to: environment.appendingPathComponent("support/tim3.json"))
    }

    func testAMissingDefaultFolderAsksForAFolder() {
        launch()

        app.typeKey("n", modifierFlags: .command)

        let panel = app.sheets.firstMatch
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        panel.buttons["Cancel"].click()
        XCTAssertTrue(claudeLog.isEmpty)
    }
}
