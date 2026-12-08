import XCTest

final class ClaudeFolderTests: Tim3TestCase {
    func testChoosingTheClaudeCodeFolderReadsSessionsFromIt() {
        app.launchEnvironment["CLAUDE_CONFIG_DIR"] = path("other-claude")
        app.launch()
        let choose = app.buttons["Choose Claude Code Folder…"]
        XCTAssertTrue(choose.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["No sessions yet"].exists)
        XCTAssertFalse(row(Self.loginBug).exists)
        checkpoint("31-no-sessions")

        choose.click()
        let confirm = app.buttons["Choose"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        app.typeKey("g", modifierFlags: [.command, .shift])
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        app.typeText(path("claude-config") + "\r")
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        confirm.click()

        XCTAssertTrue(row(Self.loginBug).waitForExistence(timeout: 10))
        XCTAssertTrue(waitUntil { (self.settingsJSON["claudeFolder"] as? String)?.hasSuffix("/claude-config") == true })

        app.menuBars.menuBarItems["File"].click()
        app.menuItems["Use Default Claude Code Folder"].click()
        XCTAssertTrue(choose.waitForExistence(timeout: 10))
        XCTAssertFalse(row(Self.loginBug).exists)
        XCTAssertTrue(waitUntil { self.settingsJSON["claudeFolder"] == nil })
    }
}
