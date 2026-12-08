import XCTest

final class SessionFilesTests: Tim3TestCase {
    private var pane: XCUIElement {
        app.descendants(matching: .any)["session-files"]
    }

    private func file(_ shown: String) -> XCUIElement {
        app.descendants(matching: .any)["file-\(shown)"]
    }

    override func prepareEnvironment() throws {
        let alpha = folder("alpha")
        let repository = Self.repository.appendingPathComponent("TestSupport/git/alpha-dot-git").path
        try FileManager.default.copyItem(atPath: repository, toPath: alpha + "/.git")
        try "two\n".write(toFile: alpha + "/README.md", atomically: true, encoding: .utf8)
    }

    func testShowsTheSessionsFilesAndFollowsNewEdits() {
        launch()
        resume(Self.loginBug)

        app.buttons["session-files-button"].click()
        XCTAssertTrue(pane.waitForExistence(timeout: 5))
        XCTAssertTrue(file("src/auth/redirect.ts").waitForExistence(timeout: 5))
        let detail = file("src/auth/redirect.ts").value as? String ?? ""
        XCTAssertTrue(detail.hasPrefix("1 edit · "), detail)
        XCTAssertTrue(file("src/auth/session.ts").exists)
        XCTAssertTrue(file("README.md").waitForExistence(timeout: 5))
        XCTAssertTrue(waitUntil { self.settingsJSON["showsSessionFiles"] as? Bool == true })

        terminal.click()
        app.typeText("edit notes.md\n")
        XCTAssertTrue(file("notes.md").waitForExistence(timeout: 10))
        XCTAssertEqual(file("notes.md").value as? String, "1 edit · now")
        XCTAssertLessThan(file("notes.md").frame.minY, file("src/auth/redirect.ts").frame.minY)
        checkpoint("23-session-files")

        app.typeText("edit README.md\n")
        XCTAssertTrue(waitUntil { (self.file("README.md").value as? String) == "1 edit · now" })

        app.typeKey("0", modifierFlags: [.command, .option])
        XCTAssertTrue(waitUntil { !self.pane.exists })
        XCTAssertTrue(waitUntil { self.settingsJSON["showsSessionFiles"] as? Bool == false })
    }

    func testTheShownSessionFollowsTheSelection() {
        launch()
        chooseMenuItem(["View", "Show Session Files"])
        XCTAssertTrue(pane.waitForExistence(timeout: 5))
        XCTAssertTrue(pane.staticTexts["No session selected"].waitForExistence(timeout: 5))

        row(Self.loginBug).click()
        XCTAssertTrue(file("src/auth/redirect.ts").waitForExistence(timeout: 5))

        row(Self.releaseNotes).click()
        XCTAssertTrue(waitUntil { !self.file("src/auth/redirect.ts").exists })
        XCTAssertTrue(pane.staticTexts["No files yet"].waitForExistence(timeout: 5))
    }
}
