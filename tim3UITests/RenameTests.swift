import XCTest

final class RenameTests: Tim3TestCase {
    override func prepareEnvironment() throws {
        let settings = #"{"sessionNames":{"\#(Self.releaseNotes)":"Old release name","\#(Self.refactorAuth)":"Old auth name"}}"#
        try Data(settings.utf8).write(to: environment.appendingPathComponent("support/tim3.json"))
    }

    private func fileText(_ sessionID: String) -> String {
        sessionFile(sessionID).flatMap { try? String(contentsOfFile: $0, encoding: .utf8) } ?? ""
    }

    private func lastLine(_ sessionID: String) -> [String: Any] {
        guard let last = fileText(sessionID).split(separator: "\n").last,
              let object = try? JSONSerialization.jsonObject(with: Data(last.utf8)) as? [String: Any] else { return [:] }
        return object
    }

    private var savedNames: [String: String] {
        settingsJSON["sessionNames"] as? [String: String] ?? [:]
    }

    private func rename(_ sessionID: String, to name: String) {
        row(sessionID).rightClick()
        app.menuItems["Rename…"].click()
        let field = app.textFields["rename-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertTrue(waitForKeyboardFocus(field))
        field.typeKey("a", modifierFlags: .command)
        field.typeText(name + "\n")
    }

    func testRenameWritesTheNameToClaudeCodeAndPersistsAcrossRelaunch() {
        launch()
        rename(Self.darkMode, to: "Dark mode work")

        XCTAssertTrue(waitUntil { self.row(Self.darkMode).label == "Dark mode work" })
        XCTAssertTrue(waitUntil {
            let line = self.lastLine(Self.darkMode)
            return line["type"] as? String == "custom-title"
                && line["customTitle"] as? String == "Dark mode work"
                && line["sessionId"] as? String == Self.darkMode
        })
        XCTAssertNil(savedNames[Self.darkMode])
        checkpoint("07-renamed")

        app.terminate()
        app = makeApp()
        launch()
        XCTAssertEqual(row(Self.darkMode).label, "Dark mode work")
        row(Self.darkMode).rightClick()
        XCTAssertTrue(app.menuItems["Rename…"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.menuItems["Reset Name"].exists)
        app.typeKey(.escape, modifierFlags: [])
    }

    func testANameSavedOnlyInTim3ResetsOrMovesToClaudeCode() {
        launch()
        XCTAssertEqual(row(Self.releaseNotes).label, "Old release name")
        let releaseNotesFile = fileText(Self.releaseNotes)

        row(Self.releaseNotes).rightClick()
        app.menuItems["Reset Name"].click()
        XCTAssertTrue(waitUntil { self.row(Self.releaseNotes).label == "Write release notes for 2.4" })
        XCTAssertTrue(waitUntil { self.savedNames[Self.releaseNotes] == nil })
        XCTAssertEqual(fileText(Self.releaseNotes), releaseNotesFile)

        XCTAssertEqual(row(Self.refactorAuth).label, "Old auth name")
        rename(Self.refactorAuth, to: "Auth split")
        XCTAssertTrue(waitUntil { self.lastLine(Self.refactorAuth)["customTitle"] as? String == "Auth split" })
        XCTAssertTrue(waitUntil { self.savedNames[Self.refactorAuth] == nil })
        XCTAssertEqual(row(Self.refactorAuth).label, "Auth split")
    }

    func testEscapeCancelsARename() {
        launch()
        let before = fileText(Self.loginBug)

        row(Self.loginBug).rightClick()
        app.menuItems["Rename…"].click()
        let field = app.textFields["rename-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertTrue(waitForKeyboardFocus(field))
        field.typeText("Something else")
        field.typeKey(.escape, modifierFlags: [])

        XCTAssertTrue(waitUntil { !field.exists })
        XCTAssertEqual(row(Self.loginBug).label, "Fix login redirect loop")
        XCTAssertEqual(fileText(Self.loginBug), before)
    }
}
