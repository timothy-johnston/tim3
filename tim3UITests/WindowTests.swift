import XCTest

final class WindowTests: Tim3TestCase {
    func testToolbarButtonOpensTheFolderPanel() {
        launch()

        app.toolbars.buttons["New Session"].click()
        let panel = app.sheets.firstMatch
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        panel.buttons["Cancel"].click()
        XCTAssertTrue(waitUntil { !panel.exists })
        XCTAssertTrue(claudeLog.isEmpty)
    }

    func testQuitAsksFirstWhileAProcessRuns() {
        launch()
        resume(Self.loginBug)
        XCTAssertTrue(waitUntil { self.screenText.contains("session \(Self.loginBug)") })

        app.typeKey("q", modifierFlags: .command)
        let cancel = app.buttons["Cancel"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Quit tim3?"].exists)
        checkpoint("14-quit-confirmation")
        cancel.click()

        XCTAssertTrue(waitUntil { !cancel.exists })
        XCTAssertEqual(app.state, .runningForeground)
        XCTAssertLessThan(heartbeatAge(Self.loginBug) ?? 99, 2.5)
    }

    func testClosingTheWindowAsksAndCancelBringsItBackWithItsTerminals() {
        launch()
        resume(Self.releaseNotes)
        XCTAssertTrue(waitUntil { self.screenText.contains("session \(Self.releaseNotes)") })

        app.typeKey("w", modifierFlags: [.command, .shift])
        let cancel = app.buttons["Cancel"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Quit tim3?"].exists)
        cancel.click()

        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(waitUntil { self.screenText.contains("session \(Self.releaseNotes)") })
        XCTAssertEqual(row(Self.releaseNotes).value as? String, "Running")
        XCTAssertLessThan(heartbeatAge(Self.releaseNotes) ?? 99, 2.5)
        XCTAssertEqual(claudeLog.count, 1)
        checkpoint("15-window-back-after-cancel")
    }

    func testClosingTheWindowWithNothingRunningQuits() {
        launch()

        app.typeKey("w", modifierFlags: [.command, .shift])

        XCTAssertTrue(app.wait(for: .notRunning, timeout: 10))
    }
}

final class NewSessionPanelTests: Tim3TestCase {
    override func prepareEnvironment() throws {
        let settings = #"{"lastFolder":"\#(folder("gamma"))"}"#
        try Data(settings.utf8).write(to: environment.appendingPathComponent("support/tim3.json"))
    }

    func testCommandNOpensThePanelAtTheLastFolderAndStartsClaudeThere() {
        launch()

        app.typeKey("n", modifierFlags: .command)
        let panel = app.sheets.firstMatch
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        checkpoint("13-new-session-panel")
        panel.buttons["Start Session"].click()

        XCTAssertTrue(waitUntil { self.claudeLog.count == 1 })
        XCTAssertTrue(claudeLog[0].hasSuffix("cwd=\(folder("gamma")) args="), claudeLog[0])
        XCTAssertTrue(newSessionRow.waitForExistence(timeout: 5))
        XCTAssertTrue(waitUntil { self.screenText.contains("stand-in claude session") })
    }
}

